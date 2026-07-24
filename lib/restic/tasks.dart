import 'dart:async';

import 'package:logging/logging.dart';
import 'package:rest_lite/src/rust/api/rustic.dart';
import 'package:rest_lite/src/rust/api/rustic/backup.dart';
import 'package:rest_lite/src/rust/api/rustic/repo_ops.dart';
import 'package:rest_lite/src/rust/api/rustic/forget.dart';
import 'package:rest_lite/src/rust/api/rustic/restore.dart';

import 'task_manager.dart';

// ========================
// 备份任务（rustic_core）
// ========================

class BackupTask extends ResticTask<BackupProgress> {
  StreamSubscription<BackupProgress>? _subscription;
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
  String? get description => "rustic_core backup ${backupPaths.join(" ")}";

  @override
  Stream<BackupProgress> start() async* {
    final stream = startBackup(
      repoPath: repositoryPath,
      password: password,
      paths: backupPaths,
    );

    await for (final data in stream) {
      yield data;
    }
  }

  @override
  Future<void> kill() async {
    await _subscription?.cancel();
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

class DeleteSnapshotsTask extends ResticTask<ForgetResult> {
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
      "rustic_core forget --keep-within ${keepDay.toString()}d + prune";

  @override
  Stream<ForgetResult> start() async* {
    final result = await forgetAndPrune(
      repoPath: repositoryPath,
      password: password,
      keepDays: keepDay,
    );
    yield result;
  }

  @override
  Future<void> kill() async {
    // rustic_core 的 forget+prune 是同步阻塞的，不支持取消
  }
}

class RestoreTask extends ResticTask<RestoreProgress> {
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
      "rustic_core restore $snapshot:$restoreTargetPath -> $savePath";

  @override
  Stream<RestoreProgress> start() async* {
    final stream = startRestore(
      repoPath: repositoryPath,
      password: password,
      snapshotId: snapshot,
      targetPath: savePath,
      restorePath: restoreTargetPath,
    );

    await for (final data in stream) {
      yield data;
    }
  }

  @override
  Future<void> kill() async {
    // 还原没有字节级进度回调和取消机制，流完成即结束
  }
}
