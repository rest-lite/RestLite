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

class BackupTask extends Task<BackupProgress> {
  StreamSubscription<BackupProgress>? _subscription;
  StreamController<BackupProgress>? _controller;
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
  Stream<BackupProgress> start() {
    // 每次 start() 都新建 controller / subscription：
    // 抢占场景下同一个 Task 实例会被 start() 两次，若复用已 close 的 controller 会抛错。
    final controller = StreamController<BackupProgress>();
    _controller = controller;

    _subscription = startBackup(
      repoPath: repositoryPath,
      password: password,
      paths: backupPaths,
    ).listen(
      (data) {
        if (!controller.isClosed) controller.add(data);
      },
      onDone: () {
        if (!controller.isClosed) controller.close();
      },
      onError: (Object e, StackTrace st) {
        if (!controller.isClosed) controller.addError(e, st);
      },
    );

    return controller.stream;
  }

  @override
  Future<void> kill() async {
    // 取消底层流订阅：FRB sink.add 返回 Err → Rust 端转发任务 break → rx drop
    // → tx.send 失败 → 备份线程 panic 中止（方案 B 断连检测）。
    // 同时关闭桥接 controller，让外层 await for 正常收尾。
    await _subscription?.cancel();
    await _controller?.close();
  }
}

class LoadSubDirTask extends Task<Map<String, Set<Node>>> {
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

class LoadSnapshotsTask extends Task<List<SnapshotMetadata>> {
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
  String? get description => "rustic_core load snapshots";

  @override
  Stream<List<SnapshotMetadata>> start() async* {
    yield await loadSnapshots(repoPath: repositoryPath, password: password);
  }

  @override
  Future<void> kill() async {
    return;
  }
}

class DeleteSnapshotsTask extends Task<ForgetProgress> {
  StreamSubscription<ForgetProgress>? _subscription;
  StreamController<ForgetProgress>? _controller;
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
  Stream<ForgetProgress> start() {
    // 与 BackupTask 同理：每次 start() 新建 controller / subscription（抢占会二次 start）。
    final controller = StreamController<ForgetProgress>();
    _controller = controller;

    _subscription = startForgetAndPrune(
      repoPath: repositoryPath,
      password: password,
      keepDays: keepDay,
    ).listen(
      (data) {
        if (!controller.isClosed) controller.add(data);
      },
      onDone: () {
        if (!controller.isClosed) controller.close();
      },
      onError: (Object e, StackTrace st) {
        if (!controller.isClosed) controller.addError(e, st);
      },
    );

    return controller.stream;
  }

  @override
  Future<void> kill() async {
    // 取消底层流订阅 → Rust 端断连检测 → forget+prune 线程在下一进度点中止。
    await _subscription?.cancel();
    await _controller?.close();
  }
}

class RestoreTask extends Task<RestoreProgress> {
  StreamSubscription<RestoreProgress>? _subscription;
  StreamController<RestoreProgress>? _controller;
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
  Stream<RestoreProgress> start() {
    // 与 BackupTask 同理：每次 start() 新建 controller / subscription（抢占会二次 start）。
    final controller = StreamController<RestoreProgress>();
    _controller = controller;

    _subscription = startRestore(
      repoPath: repositoryPath,
      password: password,
      snapshotId: snapshot,
      targetPath: savePath,
      restorePath: restoreTargetPath,
    ).listen(
      (data) {
        if (!controller.isClosed) controller.add(data);
      },
      onDone: () {
        if (!controller.isClosed) controller.close();
      },
      onError: (Object e, StackTrace st) {
        if (!controller.isClosed) controller.addError(e, st);
      },
    );

    return controller.stream;
  }

  @override
  Future<void> kill() async {
    // 取消底层流订阅 → Rust 端断连检测 → 还原线程中止（方案 B）。
    await _subscription?.cancel();
    await _controller?.close();
  }
}
