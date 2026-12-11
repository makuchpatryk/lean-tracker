// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_settings.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncSettings _$SyncSettingsFromJson(Map<String, dynamic> json) => SyncSettings(
  goalKcal: (json['goal_kcal'] as num).toInt(),
  goalProteinG: (json['goal_protein_g'] as num).toInt(),
  goalFatG: (json['goal_fat_g'] as num).toInt(),
  goalCarbsG: (json['goal_carbs_g'] as num).toInt(),
  updatedAt: DateTime.parse(json['updated_at'] as String),
);

Map<String, dynamic> _$SyncSettingsToJson(SyncSettings instance) =>
    <String, dynamic>{
      'goal_kcal': instance.goalKcal,
      'goal_protein_g': instance.goalProteinG,
      'goal_fat_g': instance.goalFatG,
      'goal_carbs_g': instance.goalCarbsG,
      'updated_at': instance.updatedAt.toIso8601String(),
    };
