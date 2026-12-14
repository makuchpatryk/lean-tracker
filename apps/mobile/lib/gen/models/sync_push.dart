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

part 'sync_push.g.dart';

/// Changed records per collection; at most 500 records in total.
@JsonSerializable()
class SyncPush {
  const SyncPush({
    this.entries,
    this.products,
    this.favorites,
    this.recents,
    this.meals,
    this.settings,
  });
  
  factory SyncPush.fromJson(Map<String, Object?> json) => _$SyncPushFromJson(json);
  
  final List<SyncEntry>? entries;
  final List<SyncOwnProduct>? products;
  final List<SyncFavorite>? favorites;
  final List<SyncRecent>? recents;
  final List<SyncMeal>? meals;
  final SyncSettings? settings;

  Map<String, Object?> toJson() => _$SyncPushToJson(this);
}
