// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'sync_changes.dart';
import 'sync_rejection.dart';

part 'sync_push_result.g.dart';

@JsonSerializable()
class SyncPushResult {
  const SyncPushResult({
    required this.rejected,
    required this.serverVersions,
  });
  
  factory SyncPushResult.fromJson(Map<String, Object?> json) => _$SyncPushResultFromJson(json);
  
  final List<SyncRejection> rejected;
  @JsonKey(name: 'server_versions')
  final SyncChanges serverVersions;

  Map<String, Object?> toJson() => _$SyncPushResultToJson(this);
}
