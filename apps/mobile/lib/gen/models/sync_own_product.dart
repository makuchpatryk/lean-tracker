// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'base_unit.dart';

part 'sync_own_product.g.dart';

@JsonSerializable()
class SyncOwnProduct {
  const SyncOwnProduct({
    required this.id,
    required this.name,
    required this.baseUnit,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.fatPer100,
    required this.carbsPer100,
    required this.isShared,
    required this.updatedAt,
    this.brand,
    this.barcode,
    this.servingSize,
    this.deletedAt,
  });
  
  factory SyncOwnProduct.fromJson(Map<String, Object?> json) => _$SyncOwnProductFromJson(json);
  
  final String id;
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
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;
  @JsonKey(name: 'deleted_at')
  final DateTime? deletedAt;

  Map<String, Object?> toJson() => _$SyncOwnProductToJson(this);
}
