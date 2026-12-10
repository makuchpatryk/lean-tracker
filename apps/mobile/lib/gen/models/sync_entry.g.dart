// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_entry.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncEntry _$SyncEntryFromJson(Map<String, dynamic> json) => SyncEntry(
  id: json['id'] as String,
  entryDate: json['entry_date'] as String,
  meal: SyncEntryMeal.fromJson(json['meal'] as String),
  productName: json['product_name'] as String,
  source: SyncEntrySource.fromJson(json['source'] as String),
  baseUnit: BaseUnit.fromJson(json['base_unit'] as String),
  kcalPer100: (json['kcal_per_100'] as num).toDouble(),
  proteinPer100: (json['protein_per_100'] as num).toDouble(),
  fatPer100: (json['fat_per_100'] as num).toDouble(),
  carbsPer100: (json['carbs_per_100'] as num).toDouble(),
  quantity: (json['quantity'] as num).toDouble(),
  unit: json['unit'] as String,
  updatedAt: DateTime.parse(json['updated_at'] as String),
  sourceRef: json['source_ref'] as String?,
  servingSize: (json['serving_size'] as num?)?.toDouble(),
  deletedAt: json['deleted_at'] == null
      ? null
      : DateTime.parse(json['deleted_at'] as String),
);

Map<String, dynamic> _$SyncEntryToJson(SyncEntry instance) => <String, dynamic>{
  'id': instance.id,
  'entry_date': instance.entryDate,
  'meal': _$SyncEntryMealEnumMap[instance.meal]!,
  'product_name': instance.productName,
  'source': _$SyncEntrySourceEnumMap[instance.source]!,
  'source_ref': instance.sourceRef,
  'base_unit': _$BaseUnitEnumMap[instance.baseUnit]!,
  'kcal_per_100': instance.kcalPer100,
  'protein_per_100': instance.proteinPer100,
  'fat_per_100': instance.fatPer100,
  'carbs_per_100': instance.carbsPer100,
  'quantity': instance.quantity,
  'unit': instance.unit,
  'serving_size': instance.servingSize,
  'updated_at': instance.updatedAt.toIso8601String(),
  'deleted_at': instance.deletedAt?.toIso8601String(),
};

const _$SyncEntryMealEnumMap = {
  SyncEntryMeal.breakfast: 'breakfast',
  SyncEntryMeal.lunch: 'lunch',
  SyncEntryMeal.dinner: 'dinner',
  SyncEntryMeal.snack: 'snack',
  SyncEntryMeal.$unknown: r'$unknown',
};

const _$SyncEntrySourceEnumMap = {
  SyncEntrySource.off: 'off',
  SyncEntrySource.own: 'own',
  SyncEntrySource.manual: 'manual',
  SyncEntrySource.$unknown: r'$unknown',
};

const _$BaseUnitEnumMap = {
  BaseUnit.g: 'g',
  BaseUnit.ml: 'ml',
  BaseUnit.$unknown: r'$unknown',
};
