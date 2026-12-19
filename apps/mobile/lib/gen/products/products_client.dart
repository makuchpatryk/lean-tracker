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

  /// Name search over own, shared and live Open Food Facts products, at most 30, in that order (FR-006).
  ///
  /// Open Food Facts is asked live for queries of 3 or more characters; a 2-character query is answered from own and shared products only. When Open Food Facts does not answer (error, timeout, rate limit of this API) the call still succeeds with own and shared products and off_unavailable = true.
  @GET('/v1/products/search')
  Future<ProductList> searchProducts({
    @Query('q') required String q,
  });

  /// Candidates for a barcode - own, then shared, then live Open Food Facts (FR-005).
  ///
  /// Open Food Facts is asked live by the code. When it does not answer (error, timeout, rate limit of this API) the call still succeeds with own and shared candidates and off_unavailable = true.
  @GET('/v1/products/barcode/{code}')
  Future<ProductList> getProductsByBarcode({
    @Path('code') required String code,
  });
}
