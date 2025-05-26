//
//  Generated code. Do not modify.
//  source: node.proto
//
// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_final_fields
// ignore_for_file: unnecessary_import, unnecessary_this, unused_import

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

class NodeVersion extends $pb.GeneratedMessage {
  factory NodeVersion({
    $fixnum.Int64? size,
    $fixnum.Int64? snapshotsTimeUs,
    $core.String? snapshotId,
    $fixnum.Int64? modificationTimeUs,
  }) {
    final $result = create();
    if (size != null) {
      $result.size = size;
    }
    if (snapshotsTimeUs != null) {
      $result.snapshotsTimeUs = snapshotsTimeUs;
    }
    if (snapshotId != null) {
      $result.snapshotId = snapshotId;
    }
    if (modificationTimeUs != null) {
      $result.modificationTimeUs = modificationTimeUs;
    }
    return $result;
  }
  NodeVersion._() : super();
  factory NodeVersion.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory NodeVersion.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'NodeVersion', package: const $pb.PackageName(_omitMessageNames ? '' : 'store'), createEmptyInstance: create)
    ..aInt64(1, _omitFieldNames ? '' : 'size')
    ..aInt64(2, _omitFieldNames ? '' : 'snapshotsTimeUs')
    ..aOS(3, _omitFieldNames ? '' : 'snapshotId')
    ..aInt64(4, _omitFieldNames ? '' : 'modificationTimeUs')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  NodeVersion clone() => NodeVersion()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  NodeVersion copyWith(void Function(NodeVersion) updates) => super.copyWith((message) => updates(message as NodeVersion)) as NodeVersion;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static NodeVersion create() => NodeVersion._();
  NodeVersion createEmptyInstance() => create();
  static $pb.PbList<NodeVersion> createRepeated() => $pb.PbList<NodeVersion>();
  @$core.pragma('dart2js:noInline')
  static NodeVersion getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<NodeVersion>(create);
  static NodeVersion? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get size => $_getI64(0);
  @$pb.TagNumber(1)
  set size($fixnum.Int64 v) { $_setInt64(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasSize() => $_has(0);
  @$pb.TagNumber(1)
  void clearSize() => $_clearField(1);

  /// 自 1970-01-01 UTC 起的微秒数
  @$pb.TagNumber(2)
  $fixnum.Int64 get snapshotsTimeUs => $_getI64(1);
  @$pb.TagNumber(2)
  set snapshotsTimeUs($fixnum.Int64 v) { $_setInt64(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasSnapshotsTimeUs() => $_has(1);
  @$pb.TagNumber(2)
  void clearSnapshotsTimeUs() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get snapshotId => $_getSZ(2);
  @$pb.TagNumber(3)
  set snapshotId($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasSnapshotId() => $_has(2);
  @$pb.TagNumber(3)
  void clearSnapshotId() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get modificationTimeUs => $_getI64(3);
  @$pb.TagNumber(4)
  set modificationTimeUs($fixnum.Int64 v) { $_setInt64(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasModificationTimeUs() => $_has(3);
  @$pb.TagNumber(4)
  void clearModificationTimeUs() => $_clearField(4);
}

class NodeHistory extends $pb.GeneratedMessage {
  factory NodeHistory({
    $core.String? name,
    $core.String? type,
    $core.String? path,
    $core.Iterable<NodeVersion>? versions,
  }) {
    final $result = create();
    if (name != null) {
      $result.name = name;
    }
    if (type != null) {
      $result.type = type;
    }
    if (path != null) {
      $result.path = path;
    }
    if (versions != null) {
      $result.versions.addAll(versions);
    }
    return $result;
  }
  NodeHistory._() : super();
  factory NodeHistory.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory NodeHistory.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'NodeHistory', package: const $pb.PackageName(_omitMessageNames ? '' : 'store'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aOS(2, _omitFieldNames ? '' : 'type')
    ..aOS(3, _omitFieldNames ? '' : 'path')
    ..pc<NodeVersion>(4, _omitFieldNames ? '' : 'versions', $pb.PbFieldType.PM, subBuilder: NodeVersion.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  NodeHistory clone() => NodeHistory()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  NodeHistory copyWith(void Function(NodeHistory) updates) => super.copyWith((message) => updates(message as NodeHistory)) as NodeHistory;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static NodeHistory create() => NodeHistory._();
  NodeHistory createEmptyInstance() => create();
  static $pb.PbList<NodeHistory> createRepeated() => $pb.PbList<NodeHistory>();
  @$core.pragma('dart2js:noInline')
  static NodeHistory getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<NodeHistory>(create);
  static NodeHistory? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get type => $_getSZ(1);
  @$pb.TagNumber(2)
  set type($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasType() => $_has(1);
  @$pb.TagNumber(2)
  void clearType() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get path => $_getSZ(2);
  @$pb.TagNumber(3)
  set path($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasPath() => $_has(2);
  @$pb.TagNumber(3)
  void clearPath() => $_clearField(3);

  @$pb.TagNumber(4)
  $pb.PbList<NodeVersion> get versions => $_getList(3);
}

class InMemoryStore extends $pb.GeneratedMessage {
  factory InMemoryStore({
    $core.Iterable<$core.MapEntry<$core.String, NodeHistory>>? nodes,
    $core.Iterable<$core.String>? snapshotRecords,
  }) {
    final $result = create();
    if (nodes != null) {
      $result.nodes.addEntries(nodes);
    }
    if (snapshotRecords != null) {
      $result.snapshotRecords.addAll(snapshotRecords);
    }
    return $result;
  }
  InMemoryStore._() : super();
  factory InMemoryStore.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory InMemoryStore.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'InMemoryStore', package: const $pb.PackageName(_omitMessageNames ? '' : 'store'), createEmptyInstance: create)
    ..m<$core.String, NodeHistory>(1, _omitFieldNames ? '' : 'nodes', entryClassName: 'InMemoryStore.NodesEntry', keyFieldType: $pb.PbFieldType.OS, valueFieldType: $pb.PbFieldType.OM, valueCreator: NodeHistory.create, valueDefaultOrMaker: NodeHistory.getDefault, packageName: const $pb.PackageName('store'))
    ..pPS(2, _omitFieldNames ? '' : 'snapshotRecords')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  InMemoryStore clone() => InMemoryStore()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  InMemoryStore copyWith(void Function(InMemoryStore) updates) => super.copyWith((message) => updates(message as InMemoryStore)) as InMemoryStore;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static InMemoryStore create() => InMemoryStore._();
  InMemoryStore createEmptyInstance() => create();
  static $pb.PbList<InMemoryStore> createRepeated() => $pb.PbList<InMemoryStore>();
  @$core.pragma('dart2js:noInline')
  static InMemoryStore getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<InMemoryStore>(create);
  static InMemoryStore? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbMap<$core.String, NodeHistory> get nodes => $_getMap(0);

  @$pb.TagNumber(2)
  $pb.PbList<$core.String> get snapshotRecords => $_getList(1);
}


const _omitFieldNames = $core.bool.fromEnvironment('protobuf.omit_field_names');
const _omitMessageNames = $core.bool.fromEnvironment('protobuf.omit_message_names');
