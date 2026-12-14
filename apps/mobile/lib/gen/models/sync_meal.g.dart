// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_meal.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncMeal _$SyncMealFromJson(Map<String, dynamic> json) => SyncMeal(
  id: json['id'] as String,
  position: (json['position'] as num).toInt(),
  updatedAt: DateTime.parse(json['updated_at'] as String),
  name: json['name'] as String?,
  deletedAt: json['deleted_at'] == null
      ? null
      : DateTime.parse(json['deleted_at'] as String),
);

Map<String, dynamic> _$SyncMealToJson(SyncMeal instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'position': instance.position,
  'updated_at': instance.updatedAt.toIso8601String(),
  'deleted_at': instance.deletedAt?.toIso8601String(),
};
