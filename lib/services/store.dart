import 'dart:io';
import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';
import 'package:logging/logging.dart';
import '../proto/generated/node.pb.dart' as proto;
import '../util/file.dart';

final log = Logger("Store Service");

class Node {
  final String name;
  final String type;
  final String path;
  final int? size;
  final DateTime snapshotsTime;
  final DateTime modificationTime;
  final String snapshotID;

  Node({
    required this.name,
    required this.type,
    required this.path,
    required this.size,
    required this.snapshotsTime,
    required this.modificationTime,
    required this.snapshotID,
  });
}

class NodeVersion {
  final int? size;
  DateTime snapshotsTime;
  String snapshotID;
  final DateTime modificationTime;

  NodeVersion({
    required this.size,
    required this.snapshotsTime,
    required this.snapshotID,
    required this.modificationTime,
  });

  proto.NodeVersion _toProto() {
    final msg = proto.NodeVersion()
      ..snapshotId = snapshotID
      ..snapshotsTimeUs = Int64(snapshotsTime.microsecondsSinceEpoch)
      ..modificationTimeUs = Int64(modificationTime.microsecondsSinceEpoch);
    if (size != null) {
      msg.size = Int64(size!);
    }
    return msg;
  }

  factory NodeVersion._fromProto(proto.NodeVersion msg) {
    return NodeVersion(
      size: msg.hasSize() ? msg.size.toInt() : null,
      snapshotsTime: DateTime.fromMicrosecondsSinceEpoch(
        msg.snapshotsTimeUs.toInt(),
        isUtc: true,
      ),
      snapshotID: msg.snapshotId,
      modificationTime: DateTime.fromMicrosecondsSinceEpoch(
        msg.modificationTimeUs.toInt(),
        isUtc: true,
      ),
    );
  }
}

class NodeHistory {
  final String name;
  final String type;
  final String path;
  final List<NodeVersion> _versions = [];

  NodeHistory(this.name, this.type, this.path);

  void addOrUpdate(Node node) {
    final newOrOld = _versions.firstWhere(
      (v) => v.modificationTime == node.modificationTime && v.size == node.size,
      orElse: () => NodeVersion(
        size: node.size,
        snapshotsTime: node.snapshotsTime,
        snapshotID: node.snapshotID,
        modificationTime: node.modificationTime,
      ),
    );

    if (!_versions.contains(newOrOld)) {
      _versions.add(newOrOld);
      return;
    }

    if (node.snapshotsTime.isAfter(newOrOld.snapshotsTime)) {
      newOrOld.snapshotsTime = node.snapshotsTime;
      newOrOld.snapshotID = node.snapshotID;
    }
  }

  List<Node> toNodes() => _versions
      .map((v) => Node(
            name: name,
            type: type,
            path: path,
            size: v.size,
            snapshotsTime: v.snapshotsTime,
            modificationTime: v.modificationTime,
            snapshotID: v.snapshotID,
          ))
      .toList();

  proto.NodeHistory _toProto() {
    return proto.NodeHistory()
      ..name = name
      ..type = type
      ..path = path
      ..versions.addAll(_versions.map((v) => v._toProto()));
  }

  factory NodeHistory._fromProto(proto.NodeHistory msg) {
    final history = NodeHistory(msg.name, msg.type, msg.path);
    for (final v in msg.versions) {
      history._versions.add(NodeVersion._fromProto(v));
    }
    return history;
  }
}

final db = InMemoryStore();

/// 快照信息存储说明
///
/// 用于记录每个快照中的文件节点的信息
///
/// 1. 对于每个节点，仅记录最新快照的信息
///    - 对于每个 node versions 记录，只存储与最大 snapshotsTime 对应的 snapshotID。
///
/// 2. 快照信息删除策略
///    - 快照本身按时间先后顺序逐条删除：
///        • 当删除一条快照时，直接删掉记录对应的snapshotID。
///        • 若某条记录仍存在，表示该文件在最新快照中依然有效；若记录已被移除，说明该文件在最新快照中已不存在。
///
/// 3. 记录已记录的快照
///    - 主表仅保留最新快照信息，无法知晓已经过记录的快照有哪些。
///    - 维护一张“已记录快照”表，用于记录所有经过记录的快照的 snapshotID。
///
/// 4. 新快照信息记录流程
///    - 记录新快照信息时，应在同一事务内：
///        a. 向“已记录快照”表写入新的 snapshotID；
///        b. 更新 snapshotID 与 snapshotsTime 为最新值。
///
/// 5. 可能出现的问题
///    - 若用户或外部进程手动删除了最新快照文件，snapshotID 仍会保留已删除的值，导致快照信息错误。
class InMemoryStore {
  final Map<String, NodeHistory> _nodes = {}; // path -> history
  final Set<String> _snapshotRecords = {}; // 已处理快照
  InMemoryStore();

  /// 插入整批快照
  void addSnapshot(List<Node> nodes) {
    for (final node in nodes) {
      final history = _nodes.putIfAbsent(
        node.path,
        () => NodeHistory(node.name, node.type, node.path),
      );
      history.addOrUpdate(node);
      _snapshotRecords.add(node.snapshotID);
    }
  }

  /// 删除快照记录
  void deleteSnapshot(Set<String> snapshotIDs) {
    // 从已记录的快照中移除指定的 snapshotIDs
    _snapshotRecords.removeAll(snapshotIDs);

    // 遍历所有节点历史记录
    final pathsToRemove = <String>[];
    _nodes.forEach((path, history) {
      // 移除匹配的版本记录
      history._versions.removeWhere((v) => snapshotIDs.contains(v.snapshotID));

      // 如果该节点没有任何版本记录，标记其路径以便后续删除
      if (history._versions.isEmpty) {
        pathsToRemove.add(path);
      }
    });

    // 从 _nodes 中移除没有版本记录的节点
    for (final path in pathsToRemove) {
      _nodes.remove(path);
    }
  }

  /// 判断某快照是否已导入
  bool contains(String snapshotID) => _snapshotRecords.contains(snapshotID);

  /// 列出 dir 下一级的所有节点（不递归）
  List<Node> getDir(String dir) {
    final normalizedDir = dir.endsWith('/') ? dir : '$dir/';

    return _nodes.values
        .where((h) {
          final path = h.path;
          if (!path.startsWith(normalizedDir)) return false;
          final relativePath = path.substring(normalizedDir.length);
          return !relativePath.contains('/');
        })
        .expand((h) => h.toNodes()) // 展开所有版本
        .toList();
  }

  proto.InMemoryStore _toProto() {
    final msg = proto.InMemoryStore();
    msg.nodes.addAll(
      _nodes.map((path, nodeHist) => MapEntry(path, nodeHist._toProto())),
    );
    msg.snapshotRecords.addAll(_snapshotRecords);
    return msg;
  }

  factory InMemoryStore._fromProto(proto.InMemoryStore msg) {
    final store = InMemoryStore();
    msg.nodes.forEach((path, nodeHistMsg) {
      store._nodes[path] = NodeHistory._fromProto(nodeHistMsg);
    });
    store._snapshotRecords.addAll(msg.snapshotRecords);
    return store;
  }

  bool _saveInProgress = false;
  bool _savePending = false;

  /// 数据先写入同一目录中的临时文件，再进行重命名，保证原子性
  /// 如果有并发的 save 调用，只保留“最后一次”真正写文件。
  Future<void> save() async {
    if (_saveInProgress) {
      _savePending = true;
      return;
    }
    _saveInProgress = true;

    do {
      _savePending = false;

      final Uint8List bytes = _toProto().writeToBuffer();
      final String targetPath = await nodesPath;
      final String tmpPath = '$targetPath.tmp';

      final tmpFile = File(tmpPath);
      await tmpFile.parent.create(recursive: true);

      try {
        await tmpFile.writeAsBytes(bytes, flush: true);
        await tmpFile.rename(targetPath);
      } catch (e) {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
        rethrow;
      }
    } while (_savePending);

    _saveInProgress = false;
  }

  Future<void> load() async {
    final file = File(await nodesPath);
    if (!await file.exists()) {
      log.fine("file not exists");
      return;
    }

    final Uint8List bytes = await file.readAsBytes();
    final protoStore = proto.InMemoryStore.fromBuffer(bytes);

    final value = InMemoryStore._fromProto(protoStore);
    log.fine("load nodes: ${value._nodes.length}");
    log.fine("load snapshots: ${value._snapshotRecords.length}");

    _nodes.clear();
    _nodes.addAll(value._nodes);

    _snapshotRecords.clear();
    _snapshotRecords.addAll(value._snapshotRecords);
  }
}
