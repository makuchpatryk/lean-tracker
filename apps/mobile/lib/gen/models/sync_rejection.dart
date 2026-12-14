// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'sync_collection.dart';
import 'sync_rejection_code.dart';

part 'sync_rejection.g.dart';

@JsonSerializable()
class SyncRejection {
  const SyncRejection({
    required this.collection,
    required this.key,
    required this.code,
  });
  
  factory SyncRejection.fromJson(Map<String, Object?> json) => _$SyncRejectionFromJson(json);
  
  final SyncCollection collection;

  /// Record id, meal id, product_key, or the constant settings for the goals.
  final String key;
  final SyncRejectionCode code;

  Map<String, Object?> toJson() => _$SyncRejectionToJson(this);
}
