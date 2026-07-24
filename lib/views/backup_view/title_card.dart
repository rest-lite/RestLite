import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../src/rust/api/rustic/backup.dart';
import '../../util/string.dart';

class TitleCard extends StatelessWidget {
  const TitleCard({
    super.key,
    required this.isBackingUp,
    required this.backingUpStream,
    required this.snapshotNumber,
    required this.backup,
    required this.cancel,
  });
  final bool isBackingUp;
  final Stream<BackupProgress> backingUpStream;
  final int snapshotNumber;
  final VoidCallback backup;
  final VoidCallback cancel;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          children: [
            IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton(
                    onPressed: isBackingUp ? null : backup,
                    child: Text(context.tr("backup_view.start_backup")),
                  ),
                  if (isBackingUp) const SizedBox(height: 8),
                  if (isBackingUp)
                    OutlinedButton(
                      onPressed: cancel,
                      child: Text(context.tr("backup_view.cancel_backup")),
                    ),
                ],
              ),
            ),
            const SizedBox(
              width: 8,
            ),
            if (!isBackingUp)
              Column(
                children: [
                  Text(context.tr("backup_view.snapshot_number",
                      namedArgs: {"number": snapshotNumber.toString()})),
                ],
              ),
            if (isBackingUp)
              Expanded(
                child: StreamBuilder(
                    stream: backingUpStream,
                    builder: (context, snapshot) {
                      var _data = snapshot.data;
                      if (_data == null) {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }
                      final totalBytes = _data.totalBytes.toInt();
                      final bytesDone = _data.bytesDone.toInt();
                      final progress =
                          totalBytes > 0 ? bytesDone / totalBytes : null;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("stage: ${_data.stage}"),
                          if (progress != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: LinearProgressIndicator(
                                value: progress,
                              ),
                            )
                          else
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: LinearProgressIndicator(),
                            ),
                          Text(context.tr("backup_view.total_bytes",
                              namedArgs: {"size": formatBytes(totalBytes)})),
                          Text(context.tr("backup_view.bytes_done", namedArgs: {
                            "size": formatBytes(bytesDone),
                            "total": formatBytes(totalBytes),
                          })),
                        ],
                      );
                    }),
              ),
          ],
        ),
      ),
    );
  }
}
