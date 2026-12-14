// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'sync_meal.g.dart';

/// One meal of the caller's list. A default meal has a fixed id (breakfast, second_breakfast, lunch, snack, dinner), a custom one a uuid. A null name means the app shows the translated name of a default meal.
@JsonSerializable()
class SyncMeal {
  const SyncMeal({
    required this.id,
    required this.position,
    required this.updatedAt,
    this.name,
    this.deletedAt,
  });
  
  factory SyncMeal.fromJson(Map<String, Object?> json) => _$SyncMealFromJson(json);
  
  final String id;
  final String? name;

  /// Order in the Diary; lower comes first.
  final int position;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;
  @JsonKey(name: 'deleted_at')
  final DateTime? deletedAt;

  Map<String, Object?> toJson() => _$SyncMealToJson(this);
}
