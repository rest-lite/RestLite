import 'dart:async';
import 'dart:isolate';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:rest_lite/restic/task_manager.dart';
import 'package:rest_lite/views/backup_view/title_card.dart';
import 'package:rest_lite/views/setting_view/setting_view.dart';
import 'package:rxdart/rxdart.dart';

import '../../pages/view_navigator.dart';
import '../../restic/tasks.dart';
import '../../services/periodic.dart';
import '../../services/restic.dart';
import '../../src/rust/api/rustic.dart' as r;
import '../../src/rust/api/rustic/backup.dart';
import '../../util/string.dart';
import 'directory_viewer.dart';
import '../../widgets/snack_bar.dart';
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
  final _nodesStreamController = StreamController<Set<NodeHistory>>();
  final _backingUpStreamController =
      StreamController<BackupProgress>.broadcast();
  late final StreamSubscription _backupServiceSubscription;
  late final StreamSubscription _retentionCheckSubscription;
  final Set<String> focusDir = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      reloadSnapshot();
      _backupServiceSubscription = BackupService.onCycleFinished.listen((_) {
        reloadSnapshot();
      });
      _retentionCheckSubscription =
          BackupRetentionCheckService.onCycleFinished.listen((_) {
        reloadSnapshot();
      });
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

  final Set<NodeHistory> nodes = {};
  late final _nodesStream = _nodesStreamController.stream
      .throttleTime(
    const Duration(milliseconds: 500),
    trailing: true,
  )
      .asyncMap((data) async {
    return await Isolate.run(() => buildDirectoryTree(data));
  });
  List<r.SnapshotMetadata>? snapshots;

  Future<void> reloadSnapshot() async {
    // 载入快照元数据列表
    final task = resticService.addTask(LoadSnapshotsTask(
        context.tr("backup_view.load_snapshots_list_task_name"),
        widget.loginContext.savePath,
        widget.loginContext.password));
    snapshots = await task.stream
        .whereType<Msg<List<r.SnapshotMetadata>>>()
        .map((msg) => msg.data)
        .first;

    // 刷新snapshots信息
    setState(() {});

    if (snapshots?.isEmpty ?? false) {
      // 无快照时清空nodes
      nodes.clear();
      _nodesStreamController.add(nodes);
    }

    // 添加快照根目录
    focusDir.addAll(
        snapshots?.expand((e) => e.paths).map((v) => toLinuxStylePath(v)) ??
            []);

    nodes.clear();
    loadDir(focusDir);
  }

  Future<void> loadDir(Set<String> paths) async {
    final futures = paths.map((path) async {
      final task = resticService.addTask(LoadSubDirTask(
        context.tr("backup_view.load_snapshots_file_task_name"),
        widget.loginContext.savePath,
        widget.loginContext.password,
        path,
      ));

      final subDir = await task.stream
          .whereType<Msg<Map<String, Set<r.Node>>>>()
          .map((msg) => msg.data)
          .first;

      nodes.addAll(subDir.entries.map((v) {
        return NodeHistory(
          name: v.value.first.name,
          type: v.value.first.nodeType is r.NodeType_Dir ? 'dir' : 'file',
          path: v.key,
          versions: v.value
              .map((n) => NodeVersion(
                    size: n.meta.size.toInt(),
                    modificationTime: DateTime.parse(n.meta.mtime ?? ""),
                  ))
              .toList(),
        );
      }));
      _nodesStreamController.add(nodes);
    });

    await Future.wait(futures);
  }

  late final _backingUpStream = _backingUpStreamController.stream.throttleTime(
    const Duration(milliseconds: 100),
    trailing: true,
  );
  bool _isBackingUp = false;
  TaskControl<BackupProgress>? backupTask;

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
        case Msg<BackupProgress> value:
          _backingUpStreamController.add(value.data);
        case MakeWay<BackupProgress>():
        case Done<BackupProgress>():
          showSuccessSnackBar(
              context, context.tr("backup_view.backup_success"));
        case Cancel<BackupProgress>():
          showInfoSnackBar(context, context.tr("backup_view.backup_cancel"));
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
