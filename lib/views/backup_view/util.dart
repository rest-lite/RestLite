import 'dart:developer';

import 'package:logging/logging.dart';

final log = Logger("Backup View Util");

class NodeVersion {
  final int? size;
  final DateTime modificationTime;

  NodeVersion({
    required this.size,
    required this.modificationTime,
  });
}

class NodeHistory {
  final String name;
  final String type;
  final String path;
  final List<NodeVersion> versions;

  NodeHistory({
    required this.name,
    required this.type,
    required this.path,
    required this.versions,
  });
}

class DirectoryVersion {
  int? size;
  DateTime fileModificationTime;
  DirectoryVersion(
    this.size,
    this.fileModificationTime,
  );
}

class FileInfo {
  final String name;
  final String path;
  final bool isDirectory;

  FileInfo(
    this.name,
    this.path,
    this.isDirectory,
  );
}

class LoginContext {
  String savePath;
  String password;

  LoginContext({required this.savePath, required this.password});
}

class DirectoryNode {
  final String name;
  final String path;
  final bool isDirectory;
  Set<DirectoryVersion> snapshots;
  List<DirectoryNode>? children;

  DirectoryNode({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.snapshots,
    this.children,
  });
}

/// 构建目录树
//
// 路径格式示例:
// "/C/Users/userA/Desktop/fileA"
// "/C/Users/userA/Desktop/fileB"
// "/C/Users/userB/Desktop/fileA"
// "/C/Users/userB/Desktop/dirA/FileA"
// "/D/File/fileA"
//
// 实现逻辑：
// 1. 按照路径级数排序
// 2. 从最低路径开始，尝试建立父路径节点及目标节点
//  2.1. 如果父路径节点已存在，跳过
//       如果父路径节点不存在，从最高路径开始，检查父路径是否包含已存在节点
//   2.1.1. 如果包含已存在节点，建立父路径节点并加入已存在节点
//          如果不包含已存在节点，建立父路径并加入根节点
//  2.2. 如果目标节点不存在，建立目标节点
//       如果目标节点已存在，报错
DirectoryNode buildDirectoryTree(Set<NodeHistory> originNodes) {
  final root = DirectoryNode(
      isDirectory: true, name: '/', path: '/', snapshots: <DirectoryVersion>{});
  Map<String, DirectoryNode> pathToNode = {r"/": root};
  DirectoryNode tree = root;

  removeFitDir(originNodes);

  var _originNodes = originNodes.toList();
  // 1.
  _originNodes.sort(
      (a, b) => a.path.split('/').length.compareTo(b.path.split('/').length));

  // 2.
  for (var originNode in _originNodes) {
    final parts =
        originNode.path.split('/').where((part) => part.isNotEmpty).toList();

    final parentIndex = parts.length - 1;
    final parentPath = parentIndex < 0
        ? root.path
        : root.path + parts.sublist(0, parentIndex).join("/");

    // 2.1.
    if (pathToNode[parentPath] == null) {
      for (var i = parts.length - 2; i >= 0; i--) {
        final lastPath = root.path + parts.sublist(0, i).join("/");

        // 2.1.1
        if (pathToNode[lastPath] != null) {
          final node = DirectoryNode(
            name: parts.sublist(i, parentIndex).join("/"),
            path: parentPath,
            isDirectory: true,
            snapshots: originNode.versions
                .map((v) => DirectoryVersion(
                      v.size,
                      v.modificationTime,
                    ))
                .toSet(),
          );

          pathToNode[parentPath] = node;
          pathToNode[lastPath]!.children ??= [];
          pathToNode[lastPath]!.children!.add(node);
          break;
        }
      }
    }

    // 2.2.
    if (pathToNode[originNode.path] == null) {
      final node = DirectoryNode(
        name: originNode.name,
        path: originNode.path,
        isDirectory: originNode.type == "dir",
        snapshots: originNode.versions
            .map((v) => DirectoryVersion(
                  v.size,
                  v.modificationTime,
                ))
            .toSet(),
      );
      pathToNode[originNode.path] = node;
      pathToNode[parentPath]!.children ??= [];
      pathToNode[parentPath]!.children!.add(node);
    } else {
      log.severe("目标节点已存在: ${originNode.path}");
    }
  }
  inspect(tree);

  return tree;
}

// 删除所有中间目录节点
void removeFitDir(Set<NodeHistory> nodes) {
  // 1. 去重：保留最后出现的同路径节点
  final uniqueMap = <String, NodeHistory>{};
  for (var node in nodes) {
    uniqueMap[node.path] = node;
  }

  // 2. 收集所有文件节点的父级目录路径
  final dirsToRemove = <String>{};
  for (var node in uniqueMap.values) {
    if (node.type == 'file') {
      final parts =
          node.path.split('/').where((p) => p.isNotEmpty).toList(); // 路径分段
      for (var i = 1; i < parts.length; i++) {
        final parentPath = '/' + parts.sublist(0, i).join('/');
        dirsToRemove.add(parentPath); // HashSet.add 是 O(1) 平均
      }
    }
  }

  // 3. 一次性过滤：移除所有需删除的目录
  nodes.retainWhere(
      (node) => !(node.type == 'dir' && dirsToRemove.contains(node.path)));
}
