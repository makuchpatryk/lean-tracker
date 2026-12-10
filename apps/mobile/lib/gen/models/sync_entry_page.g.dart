// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_entry_page.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncEntryPage _$SyncEntryPageFromJson(Map<String, dynamic> json) =>
    SyncEntryPage(
      items: (json['items'] as List<dynamic>)
          .map((e) => SyncEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasOlder: json['has_older'] as bool,
      nextAfter: json['next_after'] as String?,
    );

Map<String, dynamic> _$SyncEntryPageToJson(SyncEntryPage instance) =>
    <String, dynamic>{
      'items': instance.items,
      'next_after': instance.nextAfter,
      'has_older': instance.hasOlder,
    };
