// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'json_type.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BackupOutput _$BackupOutputFromJson(Map<String, dynamic> json) => BackupOutput(
      messageType: json['message_type'] as String,
      error: json['error'] == null
          ? null
          : BackupError.fromJson(json['error'] as Map<String, dynamic>),
      secondsElapsed: (json['seconds_elapsed'] as num?)?.toInt(),
      secondsRemaining: (json['seconds_remaining'] as num?)?.toInt(),
      errorCount: (json['error_count'] as num?)?.toInt(),
      during: json['during'] as String?,
      item: json['item'] as String?,
      filesNew: (json['files_new'] as num?)?.toInt(),
      filesChanged: (json['files_changed'] as num?)?.toInt(),
      filesUnmodified: (json['files_unmodified'] as num?)?.toInt(),
      dirsNew: (json['dirs_new'] as num?)?.toInt(),
      dirsChanged: (json['dirs_changed'] as num?)?.toInt(),
      dirsUnmodified: (json['dirs_unmodified'] as num?)?.toInt(),
      dataBlobs: (json['data_blobs'] as num?)?.toInt(),
      treeBlobs: (json['tree_blobs'] as num?)?.toInt(),
      dataAdded: (json['data_added'] as num?)?.toInt(),
      totalFilesProcessed: (json['total_files_processed'] as num?)?.toInt(),
      totalBytesProcessed: (json['total_bytes_processed'] as num?)?.toInt(),
      totalDuration: (json['total_duration'] as num?)?.toInt(),
      snapshotId: json['snapshot_id'] as String?,
      percentDone: (json['percent_done'] as num?)?.toInt(),
      totalFiles: (json['total_files'] as num?)?.toInt(),
      filesDone: (json['files_done'] as num?)?.toInt(),
      totalBytes: (json['total_bytes'] as num?)?.toInt(),
      bytesDone: (json['bytes_done'] as num?)?.toInt(),
      currentFiles: (json['current_files'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
    );

BackupError _$BackupErrorFromJson(Map<String, dynamic> json) => BackupError(
      message: json['message'] as String,
    );

SnapshotSummary _$SnapshotSummaryFromJson(Map<String, dynamic> json) =>
    SnapshotSummary(
      backupStart: json['backup_start'] as String,
      backupEnd: json['backup_end'] as String,
      filesNew: (json['files_new'] as num).toInt(),
      filesChanged: (json['files_changed'] as num).toInt(),
      filesUnmodified: (json['files_unmodified'] as num).toInt(),
      dirsNew: (json['dirs_new'] as num).toInt(),
      dirsChanged: (json['dirs_changed'] as num).toInt(),
      dirsUnmodified: (json['dirs_unmodified'] as num).toInt(),
      dataBlobs: (json['data_blobs'] as num).toInt(),
      treeBlobs: (json['tree_blobs'] as num).toInt(),
      dataAdded: (json['data_added'] as num).toInt(),
      dataAddedPacked: (json['data_added_packed'] as num).toInt(),
      totalFilesProcessed: (json['total_files_processed'] as num).toInt(),
      totalBytesProcessed: (json['total_bytes_processed'] as num).toInt(),
    );

Snapshot _$SnapshotFromJson(Map<String, dynamic> json) => Snapshot(
      parent: json['parent'] as String?,
      uid: json['uid'] as String?,
      gid: json['gid'] as String?,
      excludes: (json['excludes'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList(),
      summary: json['summary'] == null
          ? null
          : SnapshotSummary.fromJson(json['summary'] as Map<String, dynamic>),
      time: json['time'] as String,
      tree: json['tree'] as String,
      paths: (json['paths'] as List<dynamic>).map((e) => e as String).toList(),
      hostname: json['hostname'] as String,
      username: json['username'] as String,
      programVersion: json['program_version'] as String,
      id: json['id'] as String,
      shortId: json['short_id'] as String,
    );

ForgetGroup _$ForgetGroupFromJson(Map<String, dynamic> json) => ForgetGroup(
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList(),
      host: json['host'] as String,
      paths: (json['paths'] as List<dynamic>).map((e) => e as String).toList(),
      keep: (json['keep'] as List<dynamic>?)
          ?.map((e) => Snapshot.fromJson(e as Map<String, dynamic>))
          .toList(),
      remove: (json['remove'] as List<dynamic>?)
          ?.map((e) => Snapshot.fromJson(e as Map<String, dynamic>))
          .toList(),
      reasons: (json['reasons'] as List<dynamic>)
          .map((e) => KeepReason.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

KeepReason _$KeepReasonFromJson(Map<String, dynamic> json) => KeepReason(
      snapshot: Snapshot.fromJson(json['snapshot'] as Map<String, dynamic>),
      matches:
          (json['matches'] as List<dynamic>).map((e) => e as String).toList(),
    );

RestoreOutput _$RestoreOutputFromJson(Map<String, dynamic> json) =>
    RestoreOutput(
      json['message_type'] as String,
      (json['seconds_elapsed'] as num?)?.toInt(),
      (json['percent_done'] as num?)?.toInt(),
      (json['total_files'] as num?)?.toInt(),
      (json['files_restored'] as num?)?.toInt(),
      (json['files_skipped'] as num?)?.toInt(),
      (json['total_bytes'] as num?)?.toInt(),
      (json['bytes_restored'] as num?)?.toInt(),
      (json['bytes_skipped'] as num?)?.toInt(),
      json['error_message'] as String?,
      json['during'] as String?,
      json['item'] as String?,
      json['action'] as String?,
      (json['size'] as num?)?.toInt(),
    );

LsOutput _$LsOutputFromJson(Map<String, dynamic> json) => LsOutput(
      messageType: json['message_type'] as String,
      time: json['time'] as String?,
      parent: json['parent'] as String?,
      tree: json['tree'] as String?,
      paths:
          (json['paths'] as List<dynamic>?)?.map((e) => e as String).toList(),
      hostname: json['hostname'] as String?,
      username: json['username'] as String?,
      programVersion: json['program_version'] as String?,
      id: json['id'] as String?,
      shortId: json['short_id'] as String?,
      name: json['name'] as String?,
      type: json['type'] as String?,
      path: json['path'] as String?,
      size: (json['size'] as num?)?.toInt(),
      uid: (json['uid'] as num?)?.toInt(),
      gid: (json['gid'] as num?)?.toInt(),
      mode: (json['mode'] as num?)?.toInt(),
      permissions: json['permissions'] as String?,
      mtime: json['mtime'] as String?,
      atime: json['atime'] as String?,
      ctime: json['ctime'] as String?,
    );
