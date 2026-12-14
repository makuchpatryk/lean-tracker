// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'sync_entry.dart';
import 'sync_favorite.dart';
import 'sync_meal.dart';
import 'sync_own_product.dart';
import 'sync_recent.dart';
import 'sync_settings.dart';

part 'sync_changes.g.dart';

@JsonSerializable()
class SyncChanges {
  const SyncChanges({
    required this.entries,
    required this.products,
    required this.favorites,
    required this.recents,
    required this.meals,
    this.settings,
  });
  
  factory SyncChanges.fromJson(Map<String, Object?> json) => _$SyncChangesFromJson(json);
  
  final List<SyncEntry> entries;
  final List<SyncOwnProduct> products;
  final List<SyncFavorite> favorites;
  final List<SyncRecent> recents;
  final List<SyncMeal> meals;
  final SyncSettings? settings;

  Map<String, Object?> toJson() => _$SyncChangesToJson(this);
}
