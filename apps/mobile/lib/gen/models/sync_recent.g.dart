// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_recent.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncRecent _$SyncRecentFromJson(Map<String, dynamic> json) => SyncRecent(
  productKey: json['product_key'] as String,
  productSnapshot: json['product_snapshot'],
  lastQuantity: (json['last_quantity'] as num).toDouble(),
  lastUnit: json['last_unit'] as String,
  lastUsedAt: DateTime.parse(json['last_used_at'] as String),
);

Map<String, dynamic> _$SyncRecentToJson(SyncRecent instance) =>
    <String, dynamic>{
      'product_key': instance.productKey,
      'product_snapshot': instance.productSnapshot,
      'last_quantity': instance.lastQuantity,
      'last_unit': instance.lastUnit,
      'last_used_at': instance.lastUsedAt.toIso8601String(),
    };
