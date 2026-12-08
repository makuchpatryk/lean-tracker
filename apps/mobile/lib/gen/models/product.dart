// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'base_unit.dart';
import 'product_source.dart';

part 'product.g.dart';

@JsonSerializable()
class Product {
  const Product({
    required this.id,
    required this.source,
    required this.name,
    required this.baseUnit,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.fatPer100,
    required this.carbsPer100,
    required this.isShared,
    required this.isMine,
    required this.updatedAt,
    this.brand,
    this.barcode,
    this.servingSize,
  });
  
  factory Product.fromJson(Map<String, Object?> json) => _$ProductFromJson(json);
  
  final String id;
  final ProductSource source;
  final String name;
  final String? brand;
  final String? barcode;
  @JsonKey(name: 'base_unit')
  final BaseUnit baseUnit;
  @JsonKey(name: 'kcal_per_100')
  final double kcalPer100;
  @JsonKey(name: 'protein_per_100')
  final double proteinPer100;
  @JsonKey(name: 'fat_per_100')
  final double fatPer100;
  @JsonKey(name: 'carbs_per_100')
  final double carbsPer100;
  @JsonKey(name: 'serving_size')
  final double? servingSize;
  @JsonKey(name: 'is_shared')
  final bool isShared;

  /// True when the caller is the author.
  @JsonKey(name: 'is_mine')
  final bool isMine;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  Map<String, Object?> toJson() => _$ProductToJson(this);
}
