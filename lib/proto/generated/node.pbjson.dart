//
//  Generated code. Do not modify.
//  source: node.proto
//
// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_final_fields
// ignore_for_file: unnecessary_import, unnecessary_this, unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use nodeVersionDescriptor instead')
const NodeVersion$json = {
  '1': 'NodeVersion',
  '2': [
    {'1': 'size', '3': 1, '4': 1, '5': 3, '10': 'size'},
    {'1': 'snapshots_time_ms', '3': 2, '4': 1, '5': 3, '10': 'snapshotsTimeMs'},
    {'1': 'snapshot_id', '3': 3, '4': 1, '5': 9, '10': 'snapshotId'},
    {'1': 'modification_time_ms', '3': 4, '4': 1, '5': 3, '10': 'modificationTimeMs'},
  ],
};

/// Descriptor for `NodeVersion`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List nodeVersionDescriptor = $convert.base64Decode(
    'CgtOb2RlVmVyc2lvbhISCgRzaXplGAEgASgDUgRzaXplEioKEXNuYXBzaG90c190aW1lX21zGA'
    'IgASgDUg9zbmFwc2hvdHNUaW1lTXMSHwoLc25hcHNob3RfaWQYAyABKAlSCnNuYXBzaG90SWQS'
    'MAoUbW9kaWZpY2F0aW9uX3RpbWVfbXMYBCABKANSEm1vZGlmaWNhdGlvblRpbWVNcw==');

@$core.Deprecated('Use nodeHistoryDescriptor instead')
const NodeHistory$json = {
  '1': 'NodeHistory',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'type', '3': 2, '4': 1, '5': 9, '10': 'type'},
    {'1': 'path', '3': 3, '4': 1, '5': 9, '10': 'path'},
    {'1': 'versions', '3': 4, '4': 3, '5': 11, '6': '.store.NodeVersion', '10': 'versions'},
  ],
};

/// Descriptor for `NodeHistory`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List nodeHistoryDescriptor = $convert.base64Decode(
    'CgtOb2RlSGlzdG9yeRISCgRuYW1lGAEgASgJUgRuYW1lEhIKBHR5cGUYAiABKAlSBHR5cGUSEg'
    'oEcGF0aBgDIAEoCVIEcGF0aBIuCgh2ZXJzaW9ucxgEIAMoCzISLnN0b3JlLk5vZGVWZXJzaW9u'
    'Ugh2ZXJzaW9ucw==');

@$core.Deprecated('Use inMemoryStoreDescriptor instead')
const InMemoryStore$json = {
  '1': 'InMemoryStore',
  '2': [
    {'1': 'nodes', '3': 1, '4': 3, '5': 11, '6': '.store.InMemoryStore.NodesEntry', '10': 'nodes'},
    {'1': 'snapshot_records', '3': 2, '4': 3, '5': 9, '10': 'snapshotRecords'},
  ],
  '3': [InMemoryStore_NodesEntry$json],
};

@$core.Deprecated('Use inMemoryStoreDescriptor instead')
const InMemoryStore_NodesEntry$json = {
  '1': 'NodesEntry',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'value', '3': 2, '4': 1, '5': 11, '6': '.store.NodeHistory', '10': 'value'},
  ],
  '7': {'7': true},
};

/// Descriptor for `InMemoryStore`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List inMemoryStoreDescriptor = $convert.base64Decode(
    'Cg1Jbk1lbW9yeVN0b3JlEjUKBW5vZGVzGAEgAygLMh8uc3RvcmUuSW5NZW1vcnlTdG9yZS5Ob2'
    'Rlc0VudHJ5UgVub2RlcxIpChBzbmFwc2hvdF9yZWNvcmRzGAIgAygJUg9zbmFwc2hvdFJlY29y'
    'ZHMaTAoKTm9kZXNFbnRyeRIQCgNrZXkYASABKAlSA2tleRIoCgV2YWx1ZRgCIAEoCzISLnN0b3'
    'JlLk5vZGVIaXN0b3J5UgV2YWx1ZToCOAE=');

