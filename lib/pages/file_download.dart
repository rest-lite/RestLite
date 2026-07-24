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

class FileDownload extends StatefulWidget {
  const FileDownload({
    super.key,
    required this.loginContext,
    required this.fileName,
    required this.filePath,
    required this.snapshotID,
    required this.downloadPath,
  });

  final String fileName;
  final String filePath;
  final String snapshotID;
  final String downloadPath;
  final LoginContext loginContext;

  @override
  State<FileDownload> createState() => _FileDownloadState();
}

final log = Logger('File Download');

class _FileDownloadState extends State<FileDownload> {
  RestoreProgress? data;
  TaskControl<RestoreProgress>? task;

  void download(String snapshotID, String filePath, String downloadPath) async {
    final _task = resticService.addTask(RestoreTask(
      context.tr("file_download.download_task_name"),
      widget.loginContext.savePath,
      widget.loginContext.password,
      snapshotID,
      filePath,
      downloadPath,
    ));
    task = _task;

    _task.immediately();
    // 进度更新：尾节流，避免频繁重建
    _task.stream
        .whereType<Msg<RestoreProgress>>()
        .map((v) => v.data)
        .throttleTime(const Duration(milliseconds: 100), trailing: true)
        .listen((v) {
      data = v;
      setState(() {});
    });
    // 终态事件：立即刷新（task.stream 是 broadcast stream，可多次 listen）
    _task.stream
        .where(
            (v) => v is Done<RestoreProgress> || v is Cancel<RestoreProgress>)
        .listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      download(widget.snapshotID, widget.filePath, widget.downloadPath);
    });
  }

  @override
  Widget build(BuildContext context) {
    var _data = data;
    return Scaffold(
      backgroundColor: Colors.grey[200],
      body: Center(
        child: _data == null
            ? const CircularProgressIndicator(strokeWidth: 6)
            : _downloadStatus(_data),
      ),
    );
  }

  Widget _downloadStatus(RestoreProgress data) {
    final isError = data.stage.startsWith("error");
    final isDone = data.stage == "done";
    return Card(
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
                  ? context.tr("file_download.download_error")
                  : isDone
                      ? context.tr("file_download.download_success")
                      : context.tr("file_download.downloading"),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: isError ? Colors.redAccent : Colors.blueAccent,
              ),
            ),
            const SizedBox(height: 24),
            // 进度条：始终使用相同 widget 结构，避免 indeterminate/determinate 切换闪烁
            () {
              final totalBytes = data.totalBytes.toInt();
              final bytesDone = data.bytesDone.toInt();
              final progress = totalBytes > 0 ? bytesDone / totalBytes : 0.0;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: LinearProgressIndicator(value: progress),
                  ),
                  Text(
                    totalBytes > 0
                        ? "${formatBytes(bytesDone)} / ${formatBytes(totalBytes)}"
                        : context.tr("file_download.preparing"),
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
            const SizedBox(height: 24),
            if (!isDone && !isError && data.stage != "cancelled")
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  task?.cancel();
                },
                icon: const Icon(Icons.cancel),
                label: Text(context.tr("file_download.download_cancel")),
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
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
    );
  }
}
