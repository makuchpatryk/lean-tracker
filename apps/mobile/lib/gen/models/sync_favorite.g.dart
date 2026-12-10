// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_favorite.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncFavorite _$SyncFavoriteFromJson(Map<String, dynamic> json) => SyncFavorite(
  id: json['id'] as String,
  productKey: json['product_key'] as String,
  productSnapshot: json['product_snapshot'],
  updatedAt: DateTime.parse(json['updated_at'] as String),
  deletedAt: json['deleted_at'] == null
      ? null
      : DateTime.parse(json['deleted_at'] as String),
);

Map<String, dynamic> _$SyncFavoriteToJson(SyncFavorite instance) =>
    <String, dynamic>{
      'id': instance.id,
      'product_key': instance.productKey,
      'product_snapshot': instance.productSnapshot,
      'updated_at': instance.updatedAt.toIso8601String(),
      'deleted_at': instance.deletedAt?.toIso8601String(),
    };
