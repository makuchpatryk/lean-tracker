// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_push_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncPushResult _$SyncPushResultFromJson(Map<String, dynamic> json) =>
    SyncPushResult(
      rejected: (json['rejected'] as List<dynamic>)
          .map((e) => SyncRejection.fromJson(e as Map<String, dynamic>))
          .toList(),
      serverVersions: SyncChanges.fromJson(
        json['server_versions'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$SyncPushResultToJson(SyncPushResult instance) =>
    <String, dynamic>{
      'rejected': instance.rejected,
      'server_versions': instance.serverVersions,
    };
