// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product_create.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProductCreate _$ProductCreateFromJson(Map<String, dynamic> json) =>
    ProductCreate(
      name: json['name'] as String,
      baseUnit: BaseUnit.fromJson(json['base_unit'] as String),
      kcalPer100: (json['kcal_per_100'] as num).toDouble(),
      proteinPer100: (json['protein_per_100'] as num).toDouble(),
      fatPer100: (json['fat_per_100'] as num).toDouble(),
      carbsPer100: (json['carbs_per_100'] as num).toDouble(),
      id: json['id'] as String,
      isShared: json['is_shared'] as bool? ?? false,
      brand: json['brand'] as String?,
      barcode: json['barcode'] as String?,
      servingSize: (json['serving_size'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$ProductCreateToJson(ProductCreate instance) =>
    <String, dynamic>{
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
      'id': instance.id,
    };

const _$BaseUnitEnumMap = {
  BaseUnit.g: 'g',
  BaseUnit.ml: 'ml',
  BaseUnit.$unknown: r'$unknown',
};
