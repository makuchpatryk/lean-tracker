// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/product.dart';
import '../models/product_create.dart';
import '../models/product_input.dart';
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

  /// Create an own product, private unless is_shared is true (FR-008).
  @POST('/v1/products')
  Future<Product> createProduct({
    @Body() required ProductCreate body,
  });

  /// Replace an own product; only its author may (BR-009).
  @PUT('/v1/products/{id}')
  Future<Product> updateProduct({
    @Path('id') required String id,
    @Body() required ProductInput body,
  });

  /// Soft-delete an own product; only its author may. Diary entries keep their snapshot (BR-007).
  @DELETE('/v1/products/{id}')
  Future<void> deleteProduct({
    @Path('id') required String id,
  });
}
