// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'sync_favorite.g.dart';

/// One favorite per product_key; id is carried but the key is the identity.
@JsonSerializable()
class SyncFavorite {
  const SyncFavorite({
    required this.id,
    required this.productKey,
    required this.productSnapshot,
    required this.updatedAt,
    this.deletedAt,
  });
  
  factory SyncFavorite.fromJson(Map<String, Object?> json) => _$SyncFavoriteFromJson(json);
  
  final String id;
  @JsonKey(name: 'product_key')
  final String productKey;
  @JsonKey(name: 'product_snapshot')
  final dynamic productSnapshot;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;
  @JsonKey(name: 'deleted_at')
  final DateTime? deletedAt;

  Map<String, Object?> toJson() => _$SyncFavoriteToJson(this);
}
