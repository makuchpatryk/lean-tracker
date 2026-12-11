// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/product_list.dart';

part 'products_client.g.dart';

@RestApi()
abstract class ProductsClient {
  factory ProductsClient(Dio dio, {String? baseUrl}) = _ProductsClient;

  /// Name search over own, shared and Open Food Facts products, at most 30, in that order (FR-006).
  @GET('/v1/products/search')
  Future<ProductList> searchProducts({
    @Query('q') required String q,
  });

  /// Candidates for a barcode - own, then shared, then Open Food Facts (FR-005).
  @GET('/v1/products/barcode/{code}')
  Future<ProductList> getProductsByBarcode({
    @Path('code') required String code,
  });
}
