// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'sync_entry.dart';

part 'sync_entry_page.g.dart';

@JsonSerializable()
class SyncEntryPage {
  const SyncEntryPage({
    required this.items,
    required this.hasOlder,
    this.nextAfter,
  });
  
  factory SyncEntryPage.fromJson(Map<String, Object?> json) => _$SyncEntryPageFromJson(json);
  
  final List<SyncEntry> items;

  /// Present when the range has more entries; pass it as after.
  @JsonKey(name: 'next_after')
  final String? nextAfter;

  /// True when entries dated before from exist.
  @JsonKey(name: 'has_older')
  final bool hasOlder;

  Map<String, Object?> toJson() => _$SyncEntryPageToJson(this);
}
