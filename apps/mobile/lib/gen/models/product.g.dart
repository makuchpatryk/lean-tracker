// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Product _$ProductFromJson(Map<String, dynamic> json) => Product(
  id: json['id'] as String,
  source: ProductSource.fromJson(json['source'] as String),
  name: json['name'] as String,
  baseUnit: BaseUnit.fromJson(json['base_unit'] as String),
  kcalPer100: (json['kcal_per_100'] as num).toDouble(),
  proteinPer100: (json['protein_per_100'] as num).toDouble(),
  fatPer100: (json['fat_per_100'] as num).toDouble(),
  carbsPer100: (json['carbs_per_100'] as num).toDouble(),
  isShared: json['is_shared'] as bool,
  isMine: json['is_mine'] as bool,
  updatedAt: DateTime.parse(json['updated_at'] as String),
  brand: json['brand'] as String?,
  barcode: json['barcode'] as String?,
  servingSize: (json['serving_size'] as num?)?.toDouble(),
);

Map<String, dynamic> _$ProductToJson(Product instance) => <String, dynamic>{
  'id': instance.id,
  'source': _$ProductSourceEnumMap[instance.source]!,
  'name': instance.name,
  'brand': instance.brand,
  'barcode': instance.barcode,
  'base_unit': _$BaseUnitEnumMap[instance.baseUnit]!,
  'kcal_per_100': instance.kcalPer100,
  'protein_per_100': instance.proteinPer100,
  'fat_per_100': instance.fatPer100,
  'carbs_per_100': instance.carbsPer100,
  'serving_size': instance.servingSize,
  'is_shared': instance.isShared,
  'is_mine': instance.isMine,
  'updated_at': instance.updatedAt.toIso8601String(),
};

const _$ProductSourceEnumMap = {
  ProductSource.off: 'off',
  ProductSource.own: 'own',
  ProductSource.$unknown: r'$unknown',
};

const _$BaseUnitEnumMap = {
  BaseUnit.g: 'g',
  BaseUnit.ml: 'ml',
  BaseUnit.$unknown: r'$unknown',
};
