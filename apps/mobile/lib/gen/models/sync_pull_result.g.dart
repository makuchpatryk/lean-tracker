// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_pull_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncPullResult _$SyncPullResultFromJson(Map<String, dynamic> json) =>
    SyncPullResult(
      entries: (json['entries'] as List<dynamic>)
          .map((e) => SyncEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      products: (json['products'] as List<dynamic>)
          .map((e) => SyncOwnProduct.fromJson(e as Map<String, dynamic>))
          .toList(),
      favorites: (json['favorites'] as List<dynamic>)
          .map((e) => SyncFavorite.fromJson(e as Map<String, dynamic>))
          .toList(),
      recents: (json['recents'] as List<dynamic>)
          .map((e) => SyncRecent.fromJson(e as Map<String, dynamic>))
          .toList(),
      meals: (json['meals'] as List<dynamic>)
          .map((e) => SyncMeal.fromJson(e as Map<String, dynamic>))
          .toList(),
      nextCursor: (json['next_cursor'] as num).toInt(),
      hasMore: json['has_more'] as bool,
      settings: json['settings'] == null
          ? null
          : SyncSettings.fromJson(json['settings'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$SyncPullResultToJson(SyncPullResult instance) =>
    <String, dynamic>{
      'entries': instance.entries,
      'products': instance.products,
      'favorites': instance.favorites,
      'recents': instance.recents,
      'meals': instance.meals,
      'settings': instance.settings,
      'next_cursor': instance.nextCursor,
      'has_more': instance.hasMore,
    };
