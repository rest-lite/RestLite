import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:rest_lite/src/rust/api/rustic.dart';
import 'package:rxdart/rxdart.dart';

import '../util/file.dart';
import 'json_type.dart';
import 'core.dart';
import '../ffi/kill.dart';
import 'task_manager.dart';

const ignoreKillMassage = [
  "signal interrupt received, cleaning up",
  "unable to save snapshot: context canceled",
  "context canceled"
];

class BackupTask extends ResticTask<BackupOutput> {
  Future<Process>? process;
  String repositoryPath;
  List<String> backupPaths;
  String password;
  final String _name;
  BackupTask(
    this._name,
    this.backupPaths,
    this.repositoryPath,
    this.password,
  );

  final log = Logger("Backup Task");

  @override
  String get name => _name;
  @override
  bool get concurrent => false;
  @override
  String? get description =>
      "restic -r $repositoryPath backup ${backupPaths.join(" ")}";

  @override
  Stream<BackupOutput> start() async* {
    process = Process.start(
      resticPath,
      ['-r', repositoryPath, "backup", ...backupPaths, "--json"],
      environment: {
        resticPassword: password,
      },
    );

    var _process = await process;
    if (_process == null) throw Exception("无法获取到process");

    var stdoutStream =
        _process.stdout.transform(utf8.decoder).map((multiLineJson) {
      List<String> lines = multiLineJson.trim().split('\n');
      return BackupOutput.fromJson(jsonDecode(lines.last));
    });

    var stderrStream = _process.stderr
        .transform(utf8.decoder)
        .where((multiLineJson) =>
            !ignoreKillMassage.any((v) => multiLineJson.contains(v)))
        .map((multiLineJson) {
      List<String> lines = multiLineJson.trim().split('\n');

      return BackupOutput.fromJson(jsonDecode(lines.last));
    });

    final mergedStream =
        MergeStream<BackupOutput>([stdoutStream, stderrStream]);

    await for (var line in mergedStream) {
      yield line;
    }

    int exitCode = await _process.exitCode;
    switch (exitCode) {
      case 0:
        break;
      case 1: // SIGINT
        break;
      case 130:
        break;
      default:
        log.severe("未处理的退出代码:" + exitCode.toString());
    }
  }

  @override
  Future<void> kill() async {
    final _process = (await process);
    if (_process == null) throw Exception("无法获取到process");
    int pid = _process.pid;

    sendCtrlCEvent(pid);
  }
}

class LoadSubDirTask extends ResticTask<Map<String, Set<Node>>> {
  String repositoryPath;
  String path;
  String password;
  final String _name;
  LoadSubDirTask(
    this._name,
    this.repositoryPath,
    this.password,
    this.path,
  );

  final log = Logger("Load File Task");

  @override
  bool get concurrent => true;
  @override
  String get name => _name;
  @override
  String? get description => "rustic core load subdir: $path";

  @override
  Stream<Map<String, Set<Node>>> start() async* {
    yield await subDir(
        repoPath: repositoryPath, password: password, path: path);
  }

  @override
  Future<void> kill() async {
    return;
  }
}

class LoadSnapshotsTask extends ResticTask<List<SnapshotMetadata>> {
  String repositoryPath;
  String password;
  final String _name;
  LoadSnapshotsTask(this._name, this.repositoryPath, this.password);

  final log = Logger("Load Snapshots Task");

  @override
  bool get concurrent => true;
  @override
  String get name => _name;
  @override
  String? get description => "restic -r $repositoryPath snapshots";

  @override
  Stream<List<SnapshotMetadata>> start() async* {
    yield await loadSnapshots(repoPath: repositoryPath, password: password);
  }

  @override
  Future<void> kill() async {
    return;
  }
}

class DeleteSnapshotsTask extends ResticTask<ForgetGroup> {
  Future<Process>? process;
  String repositoryPath;
  String password;
  int keepDay;
  final String _name;
  DeleteSnapshotsTask(
      this._name, this.keepDay, this.repositoryPath, this.password);

  final log = Logger("Delete Snapshots Task");

  @override
  bool get concurrent => false;
  @override
  String get name => _name;
  @override
  String? get description =>
      "restic -r $repositoryPath forget --keep-within ${keepDay.toString()}d";

  @override
  Stream<ForgetGroup> start() async* {
    // restic -r <REPO> forget  forget --keep-within <day>d --json
    process = Process.start(
      resticPath,
      [
        '-r',
        repositoryPath,
        "forget",
        "--keep-within",
        "${keepDay.toString()}d",
        "--json"
      ],
      environment: {
        resticPassword: password,
      },
    );

    var _process = await process;
    if (_process == null) throw Exception("无法获取到process");

    var stdoutStream = _process.stdout.transform(utf8.decoder).transform(
        createJsonTransformer<ForgetGroup>(ForgetGroup.fromJson, log.severe));

    _process.stderr
        .transform(utf8.decoder)
        .where((multiLineJson) =>
            !ignoreKillMassage.any((v) => multiLineJson.contains(v)))
        .forEach((multiLineJson) {
      log.severe(multiLineJson);
    });

    final mergedStream = MergeStream<ForgetGroup>([stdoutStream]);

    await for (var line in mergedStream) {
      yield line;
    }

    int exitCode = await _process.exitCode;
    switch (exitCode) {
      case 0:
        break;
      case 1:
        break;
      case 130:
        break;
      default:
        log.severe("未处理的退出代码:" + exitCode.toString());
    }

    // restic -r <REPO> prune
    await Process.run(resticPath, [
      '-r',
      repositoryPath,
      "prune",
    ], environment: {
      resticPassword: password,
    });
  }

  @override
  Future<void> kill() async {
    final _process = (await process);
    if (_process == null) throw Exception("无法获取到process");
    int pid = _process.pid;

    sendCtrlCEvent(pid);
  }
}

class RestoreTask extends ResticTask<RestoreOutput> {
  Future<Process>? process;
  final String repositoryPath;
  final String password;
  final String savePath;
  final String restoreTargetPath;
  final String snapshot;
  final String _name;
  RestoreTask(this._name, this.repositoryPath, this.password, this.snapshot,
      this.restoreTargetPath, this.savePath);

  final log = Logger("Restore Task");

  @override
  bool get concurrent => true;
  @override
  String get name => _name;
  @override
  String? get description =>
      "restic -r $repositoryPath restore $snapshot:${path.dirname(restoreTargetPath)} --target $savePath --include ${path.basename(restoreTargetPath)}";

  // restic -r <repo> restore <snapshot>:<prefix_path> --target <save_path> --include <restore_target> --json
  @override
  Stream<RestoreOutput> start() async* {
    path.dirname(restoreTargetPath);
    process = Process.start(
      resticPath,
      [
        '-r',
        repositoryPath,
        "restore",
        "$snapshot:${path.dirname(restoreTargetPath)}",
        "--target",
        savePath,
        "--include",
        path.basename(restoreTargetPath),
        "--json"
      ],
      environment: {
        resticPassword: password,
      },
    );

    var _process = await process;
    if (_process == null) throw Exception("无法获取到process");

    var stdoutStream = _process.stdout.transform(utf8.decoder).transform(
        createJsonTransformer<RestoreOutput>(
            RestoreOutput.fromJson, log.severe));

    _process.stderr
        .transform(utf8.decoder)
        .where((multiLineJson) =>
            !ignoreKillMassage.any((v) => multiLineJson.contains(v)))
        .forEach((multiLineJson) {
      log.severe(multiLineJson);
    });

    final mergedStream = MergeStream<RestoreOutput>([stdoutStream]);

    await for (var line in mergedStream) {
      yield line;
    }

    int exitCode = await _process.exitCode;
    switch (exitCode) {
      case 0:
        break;
      case 1:
        break;
      case 130:
        break;
      default:
        log.severe("未处理的退出代码:" + exitCode.toString());
    }
  }

  @override
  Future<void> kill() async {
    final _process = (await process);
    if (_process == null) throw Exception("无法获取到process");
    int pid = _process.pid;

    sendCtrlCEvent(pid);
  }
}

StreamTransformer<String, T> createJsonTransformer<T>(
  T Function(Map<String, dynamic>) fromJson,
  void Function(String) onError,
) {
  String buffer = '';

  // 适应的数据格式为: "{v:1}\n{v:2}\n{v:"
  // 返回 "{v:"
  String? tryParseBuffer(EventSink<T> sink, String buffer) {
    List<String> parts = buffer.split('\n');
    for (final part in parts) {
      try {
        final decoded = jsonDecode(part);
        if (decoded is Map<String, dynamic>) {
          sink.add(fromJson(decoded));
        } else if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              sink.add(fromJson(item));
            }
          }
        }
      } catch (_) {
        return parts.last;
      }
    }
    return null;
  }

  return StreamTransformer<String, T>.fromHandlers(
    handleData: (chunk, sink) {
      buffer += chunk;
      buffer = tryParseBuffer(sink, buffer) ?? '';
    },
    handleDone: (sink) {
      // 流结束时如果缓存中还有数据，再次尝试解析
      if (buffer.isNotEmpty && tryParseBuffer(sink, buffer) != null) {
        onError("结束时剩余数据解析失败：$buffer");
      }
      sink.close();
    },
  );
}
