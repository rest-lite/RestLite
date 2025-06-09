import 'dart:async';
import 'dart:isolate';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:rest_lite/restic/task_manager.dart';
import 'package:rest_lite/util/string.dart';
import 'package:rest_lite/views/backup_view/title_card.dart';
import 'package:rest_lite/views/setting_view/setting_view.dart';
import 'package:rxdart/rxdart.dart';

import '../../pages/view_navigator.dart';
import '../../restic/json_type.dart';
import '../../restic/tasks.dart';
import '../../services/periodic.dart';
import '../../services/restic.dart';
import '../../services/store.dart';
import 'directory_viewer.dart';
import 'snack_bar.dart';
import 'target_empty_dialog.dart';
import 'util.dart';

final log = Logger('Backup View');

class BackupView extends StatefulWidget {
  const BackupView({
    required this.loginContext,
    required this.settingContext,
    required this.pageBuild,
    super.key,
  });

  final LoginContext loginContext;
  final SettingContext settingContext;
  final PageBuild pageBuild;
  @override
  State<BackupView> createState() => _BackupViewState();
}

class _BackupViewState extends State<BackupView> {
  // 定时任务监听
  late final StreamSubscription _backupServiceSubscription;
  late final StreamSubscription _retentionCheckSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      focusDir = widget.settingContext.backupPaths
          .map((v) => toLinuxStylePath(v))
          .toSet();
      _backupServiceSubscription = BackupService.onCycleFinished.listen((_) {
        reloadSnapshot();
      });
      _retentionCheckSubscription =
          BackupRetentionCheckService.onCycleFinished.listen((_) {
        reloadSnapshot();
      });

      reloadSnapshot();
    });
  }

  @override
  void didUpdateWidget(covariant BackupView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loginContext != widget.loginContext) {
      reloadSnapshot();
    }
  }

  @override
  void dispose() {
    _nodesStreamController.close();
    _backingUpStreamController.close();
    _backupServiceSubscription.cancel();
    _retentionCheckSubscription.cancel();
    super.dispose();
  }

  // 文件节点流
  final _nodesStreamController = StreamController<Set<Node>>();
  late final _nodesStream = _nodesStreamController.stream
      .throttleTime(
    const Duration(milliseconds: 500),
    trailing: true,
  )
      .asyncMap((data) async {
    return await Isolate.run(() => buildDirectoryTree(data));
  });
  List<Snapshot>? snapshots;
  late final Set<String> focusDir;

  /// 重新载入快照信息
  Future<void> reloadSnapshot() async {
    final _focusDir = focusDir.toSet();

    snapshots = await snapshotList(
      widget.loginContext.savePath,
      widget.loginContext.password,
      context,
    );

    // 刷新显示的snapshots信息
    setState(() {});

    if (snapshots?.isEmpty ?? false) {
      // 无快照时清空nodes
      nodes.clear();
      _nodesStreamController.add(nodes);
    }

    // 记载未记录的快照信息
    final tasks = snapshots?.where((v) => !db.contains(v.id)).map((v) async {
      return fileList(
        widget.loginContext.savePath,
        v.id,
        widget.loginContext.password,
        context,
      );
    });

    tasks?.forEach((v) async {
      final snapshotsNodes = await v;
      if (snapshotsNodes != null) {
        db.addSnapshot(snapshotsNodes);
        db.save();

        // 刷新nodes
        nodes.clear();
        loadDir(_focusDir);
      }
    });

    // 刷新nodes
    nodes.clear();
    loadDir(_focusDir);
  }

  final Set<Node> nodes = {};

  /// 加载目录至nodes
  void loadDir(Set<String> paths) async {
    for (final path in paths) {
      final v = db.getDir(path);
      nodes.addAll(v);
      _nodesStreamController.add(nodes);
    }
  }

  // 备份事件流
  final _backingUpStreamController = StreamController<BackupOutput>();
  late final _backingUpStream = _backingUpStreamController.stream.throttleTime(
    const Duration(milliseconds: 100),
    trailing: true,
  );
  bool _isBackingUp = false;
  TaskControl<BackupOutput>? backupTask;

  Future<void> _backup() async {
    if (widget.settingContext.backupPaths.isEmpty) {
      showTargetEmptyDialog(context);
      return;
    }
    setState(() {
      _isBackingUp = true;
    });

    backupTask = resticService.addTask(BackupTask(
        context.tr("backup_view.backup_task_name"),
        widget.settingContext.backupPaths,
        widget.loginContext.savePath,
        widget.loginContext.password));

    await for (final data in backupTask!.stream) {
      switch (data) {
        case Msg<BackupOutput> value:
          _backingUpStreamController.add(value.data);
        case MakeWay<BackupOutput>():
        case Done<BackupOutput>():
          showBackupSuccessSnackBar(context);
        case Cancel<BackupOutput>():
          showBackupCancelSnackBar(context);
      }
    }

    reloadSnapshot();
    setState(() {
      _isBackingUp = false;
    });
  }

  void _cancelBackup() {
    backupTask?.cancel();
    setState(() {
      _isBackingUp = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TitleCard(
          isBackingUp: _isBackingUp,
          backingUpStream: _backingUpStream,
          snapshotNumber: snapshots?.length ?? 0,
          backup: _backup,
          cancel: _cancelBackup,
        ),
        Expanded(
            child: StreamBuilder(
          stream: _nodesStream,
          builder: (context, snapshot) {
            var _data = snapshot.data;
            if (_data == null) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }
            return DirectoryViewer(
              root: _data,
              loadDirectory: (dir) async {
                focusDir.add(dir);
                loadDir({dir});
              },
              showDetail: (path) => widget.pageBuild.buildFileDetailPage(path),
            );
          },
        )),
      ],
    );
  }
}
