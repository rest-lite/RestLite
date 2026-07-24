import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:rxdart/rxdart.dart';

import '../restic/task_manager.dart';
import '../restic/tasks.dart';
import '../services/restic.dart';
import '../src/rust/api/rustic/restore.dart';
import '../util/string.dart';
import '../views/backup_view/util.dart';

class FileRestore extends StatefulWidget {
  const FileRestore({
    super.key,
    required this.loginContext,
    required this.fileName,
    required this.filePath,
    required this.snapshotID,
    required this.targetPath,
  });

  final String fileName;
  final String filePath;
  final String snapshotID;
  final String targetPath;
  final LoginContext loginContext;

  @override
  State<FileRestore> createState() => _FileRestoreState();
}

final log = Logger('File Restore');

class _FileRestoreState extends State<FileRestore> {
  RestoreProgress? data;
  TaskControl<RestoreProgress>? task;
  StreamSubscription<RestoreProgress>? _progressSub;
  StreamSubscription<TaskRunning<RestoreProgress>>? _doneSub;

  void restore(String snapshotID, String filePath, String targetPath) async {
    final _task = resticService.addTask(RestoreTask(
      context.tr("file_restore.restore_task_name"),
      widget.loginContext.savePath,
      widget.loginContext.password,
      snapshotID,
      filePath,
      targetPath,
    ));
    task = _task;

    _task.immediately();
    // 进度更新：尾节流，避免频繁重建
    _progressSub = _task.stream
        .whereType<Msg<RestoreProgress>>()
        .map((v) => v.data)
        .throttleTime(const Duration(milliseconds: 100), trailing: true)
        .listen((v) {
      if (!mounted) return;
      data = v;
      setState(() {});
    });
    // 终态事件：立即刷新（task.stream 是 broadcast stream，可多次 listen）
    _doneSub = _task.stream
        .where(
            (v) => v is Done<RestoreProgress> || v is Cancel<RestoreProgress>)
        .listen((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _buildStats(RestoreProgress data) {
    final stats = [
      if (data.filesRestored > BigInt.zero)
        _statRow(Icons.add_circle_outline, '新增还原', data.filesRestored.toInt()),
      if (data.filesUnchanged > BigInt.zero)
        _statRow(
            Icons.skip_next_outlined, '跳过(未变更)', data.filesUnchanged.toInt()),
      if (data.filesVerified > BigInt.zero)
        _statRow(Icons.verified_outlined, '已验证跳过', data.filesVerified.toInt()),
      if (data.filesModified > BigInt.zero)
        _statRow(Icons.edit_outlined, '已覆盖修改', data.filesModified.toInt()),
      if (data.filesAdditional > BigInt.zero)
        _statRow(Icons.warning_amber_outlined, '目标额外文件',
            data.filesAdditional.toInt()),
    ];
    if (stats.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('文件统计',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 6),
          ...stats,
        ],
      ),
    );
  }

  Widget _statRow(IconData icon, String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey[600]),
          const SizedBox(width: 6),
          Text('$label: ',
              style: TextStyle(fontSize: 13, color: Colors.grey[700])),
          Text(
            '$count',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      restore(widget.snapshotID, widget.filePath, widget.targetPath);
    });
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    _doneSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var _data = data;
    return Scaffold(
      backgroundColor: Colors.grey[200],
      body: Center(
        child: _data == null
            ? const CircularProgressIndicator(strokeWidth: 6)
            : _restoreStatus(_data),
      ),
    );
  }

  Widget _restoreStatus(RestoreProgress data) {
    final isError = data.stage.startsWith("error");
    final isDone = data.stage == "done";
    return SingleChildScrollView(
      child: Card(
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 6,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isError
                    ? context.tr("file_restore.restore_error")
                    : isDone
                        ? context.tr("file_restore.restore_success")
                        : context.tr("file_restore.restoring"),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: isError ? Colors.redAccent : Colors.blueAccent,
                ),
              ),
              const SizedBox(height: 24),
              () {
                final totalBytes = data.totalBytes.toInt();
                final bytesDone = data.bytesDone.toInt();
                // 终态（成功/失败）时进度条永远拉满，或保持 indeterminate 留给错误态
                final double? progress;
                final String label;
                if (isDone) {
                  // 已完成：无论 totalBytes 多少，进度条满
                  progress = 1.0;
                  label = totalBytes > 0
                      ? "${formatBytes(bytesDone)} / ${formatBytes(totalBytes)}"
                      : context.tr("file_restore.all_skipped");
                } else if (totalBytes > 0) {
                  progress = bytesDone / totalBytes;
                  label =
                      "${formatBytes(bytesDone)} / ${formatBytes(totalBytes)}";
                } else {
                  // totalBytes == 0 且尚未完成 → 真正的准备中
                  progress = null; // indeterminate
                  label = context.tr("file_restore.preparing");
                }
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: LinearProgressIndicator(value: progress),
                    ),
                    Text(
                      label,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                );
              }(),
              const SizedBox(height: 12),
              Text(
                widget.fileName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                data.stage,
                style: const TextStyle(fontSize: 16, color: Colors.grey),
              ),
              // 文件统计信息
              if (data.filesRestored > BigInt.zero ||
                  data.filesUnchanged > BigInt.zero ||
                  data.filesModified > BigInt.zero)
                _buildStats(data),
              const SizedBox(height: 24),
              if (!isDone && !isError && data.stage != "cancelled")
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    task?.cancel();
                  },
                  icon: const Icon(Icons.cancel),
                  label: Text(context.tr("file_restore.restore_cancel")),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 32, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    textStyle: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.done),
                  label: Text(context.tr("confirm")),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 32, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    textStyle: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
