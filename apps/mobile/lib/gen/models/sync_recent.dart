// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'sync_recent.g.dart';

/// Recent product; last_used_at is its timestamp. The server keeps the 20 newest per user and has no tombstones.
@JsonSerializable()
class SyncRecent {
  const SyncRecent({
    required this.productKey,
    required this.productSnapshot,
    required this.lastQuantity,
    required this.lastUnit,
    required this.lastUsedAt,
  });
  
  factory SyncRecent.fromJson(Map<String, Object?> json) => _$SyncRecentFromJson(json);
  
  @JsonKey(name: 'product_key')
  final String productKey;
  @JsonKey(name: 'product_snapshot')
  final dynamic productSnapshot;
  @JsonKey(name: 'last_quantity')
  final double lastQuantity;
  @JsonKey(name: 'last_unit')
  final String lastUnit;
  @JsonKey(name: 'last_used_at')
  final DateTime lastUsedAt;

  Map<String, Object?> toJson() => _$SyncRecentToJson(this);
}
