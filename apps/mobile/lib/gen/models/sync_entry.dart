// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'base_unit.dart';
import 'sync_entry_source.dart';

part 'sync_entry.g.dart';

@JsonSerializable()
class SyncEntry {
  const SyncEntry({
    required this.id,
    required this.entryDate,
    required this.meal,
    required this.productName,
    required this.source,
    required this.baseUnit,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.fatPer100,
    required this.carbsPer100,
    required this.quantity,
    required this.unit,
    required this.updatedAt,
    this.sourceRef,
    this.servingSize,
    this.deletedAt,
  });
  
  factory SyncEntry.fromJson(Map<String, Object?> json) => _$SyncEntryFromJson(json);
  
  final String id;

  /// Local calendar day, yyyy-MM-dd (BR-004).
  @JsonKey(name: 'entry_date')
  final String entryDate;

  /// Id of a meal of the user (SyncMeal); an id the server does not know is accepted.
  final String meal;
  @JsonKey(name: 'product_name')
  final String productName;
  final SyncEntrySource source;
  @JsonKey(name: 'source_ref')
  final String? sourceRef;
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
  final double quantity;

  /// The base unit or serving.
  final String unit;
  @JsonKey(name: 'serving_size')
  final double? servingSize;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;
  @JsonKey(name: 'deleted_at')
  final DateTime? deletedAt;

  Map<String, Object?> toJson() => _$SyncEntryToJson(this);
}
