// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'product.dart';

part 'product_list.g.dart';

@JsonSerializable()
class ProductList {
  const ProductList({
    required this.items,
    required this.offUnavailable,
  });
  
  factory ProductList.fromJson(Map<String, Object?> json) => _$ProductListFromJson(json);
  
  final List<Product> items;

  /// True when Open Food Facts could not be asked or did not answer; items then hold own and shared products only.
  @JsonKey(name: 'off_unavailable')
  final bool offUnavailable;

  Map<String, Object?> toJson() => _$ProductListToJson(this);
}
