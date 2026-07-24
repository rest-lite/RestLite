import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';

import '../src/rust/api/rustic.dart' as r;
import '../src/rust/api/rustic/repo_ops.dart' as ro;
import '../util/string.dart';
import '../views/backup_view/util.dart';
import 'view_navigator.dart';

class FileDetail extends StatefulWidget {
  const FileDetail({
    super.key,
    this.loginContext,
    required this.pageBuild,
    required this.fileInfo,
  });

  final FileInfo fileInfo;
  final LoginContext? loginContext;
  final PageBuild pageBuild;

  @override
  State<FileDetail> createState() => _FileDetailState();
}

final log = Logger('File Detail');

class _FileDetailState extends State<FileDetail> {
  Future<void> download(String snapshotID, String fileName, filePath) async {
    String? selectedDirectory = await FilePicker.platform.getDirectoryPath();
    if (selectedDirectory == null) {
      return;
    }
    widget.pageBuild.buildFileDownloadPage(
        fileName, filePath, snapshotID, selectedDirectory);
  }

  final List<r.NodeHistory> nodeHistory = [];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      var x = await ro.nodeHistory(
        repoPath: widget.loginContext!.savePath,
        password: widget.loginContext!.password,
        path: widget.fileInfo.path,
      );
      nodeHistory.addAll(x);
      nodeHistory
          .sort((a, b) => a.node.meta.mtime!.compareTo(b.node.meta.mtime!));
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.fileInfo.name,
          textWidthBasis: TextWidthBasis.parent,
          overflow: TextOverflow.fade,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: Container(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
                child: nodeHistory.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(),
                      )
                    : ListView.builder(
                        itemCount: nodeHistory.length,
                        itemBuilder: (context, index) {
                          final node = nodeHistory[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            child: ListTile(
                              leading: const Icon(Icons.insert_drive_file),
                              title: Text(context.tr(
                                  "file_detail.file_modification_time",
                                  namedArgs: {
                                    "date":
                                        formatDateTime(node.node.meta.mtime!)
                                  })),
                              subtitle: Text(node.node.meta.size.toInt() == 0
                                  ? context.tr("file_detail.unknown_file_size")
                                  : context.tr("file_detail.file_size",
                                      namedArgs: {
                                          "size": formatBytes(
                                              node.node.meta.size.toInt())
                                        })),
                              trailing: ElevatedButton(
                                onPressed: () => download(
                                    node.snapshots.last.id,
                                    widget.fileInfo.name,
                                    widget.fileInfo.path),
                                child: Text(context.tr("file_detail.download")),
                              ),
                            ),
                          );
                        })),
          ],
        ),
      ),
    );
  }
}
