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

part 'sync_pull_result.g.dart';

/// A page of changes in cursor order.
@JsonSerializable()
class SyncPullResult {
  const SyncPullResult({
    required this.entries,
    required this.products,
    required this.favorites,
    required this.recents,
    required this.meals,
    required this.nextCursor,
    required this.hasMore,
    this.settings,
  });
  
  factory SyncPullResult.fromJson(Map<String, Object?> json) => _$SyncPullResultFromJson(json);
  
  final List<SyncEntry> entries;
  final List<SyncOwnProduct> products;
  final List<SyncFavorite> favorites;
  final List<SyncRecent> recents;
  final List<SyncMeal> meals;
  final SyncSettings? settings;
  @JsonKey(name: 'next_cursor')
  final int nextCursor;
  @JsonKey(name: 'has_more')
  final bool hasMore;

  Map<String, Object?> toJson() => _$SyncPullResultToJson(this);
}
