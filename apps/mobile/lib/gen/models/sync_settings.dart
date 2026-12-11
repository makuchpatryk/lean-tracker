// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'sync_settings.g.dart';

/// The goals of the caller; one record per user.
@JsonSerializable()
class SyncSettings {
  const SyncSettings({
    required this.goalKcal,
    required this.goalProteinG,
    required this.goalFatG,
    required this.goalCarbsG,
    required this.updatedAt,
  });
  
  factory SyncSettings.fromJson(Map<String, Object?> json) => _$SyncSettingsFromJson(json);
  
  @JsonKey(name: 'goal_kcal')
  final int goalKcal;
  @JsonKey(name: 'goal_protein_g')
  final int goalProteinG;
  @JsonKey(name: 'goal_fat_g')
  final int goalFatG;
  @JsonKey(name: 'goal_carbs_g')
  final int goalCarbsG;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  Map<String, Object?> toJson() => _$SyncSettingsToJson(this);
}
