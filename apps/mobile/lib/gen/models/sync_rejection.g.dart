// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_rejection.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncRejection _$SyncRejectionFromJson(Map<String, dynamic> json) =>
    SyncRejection(
      collection: SyncCollection.fromJson(json['collection'] as String),
      key: json['key'] as String,
      code: SyncRejectionCode.fromJson(json['code'] as String),
    );

Map<String, dynamic> _$SyncRejectionToJson(SyncRejection instance) =>
    <String, dynamic>{
      'collection': _$SyncCollectionEnumMap[instance.collection]!,
      'key': instance.key,
      'code': _$SyncRejectionCodeEnumMap[instance.code]!,
    };

const _$SyncCollectionEnumMap = {
  SyncCollection.entries: 'entries',
  SyncCollection.products: 'products',
  SyncCollection.favorites: 'favorites',
  SyncCollection.recents: 'recents',
  SyncCollection.meals: 'meals',
  SyncCollection.settings: 'settings',
  SyncCollection.$unknown: r'$unknown',
};

const _$SyncRejectionCodeEnumMap = {
  SyncRejectionCode.validationError: 'VALIDATION_ERROR',
  SyncRejectionCode.duplicateBarcode: 'DUPLICATE_BARCODE',
  SyncRejectionCode.forbidden: 'FORBIDDEN',
  SyncRejectionCode.$unknown: r'$unknown',
};
