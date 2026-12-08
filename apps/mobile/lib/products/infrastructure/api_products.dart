import 'package:dio/dio.dart';

import '../../gen/models/base_unit.dart' as api;
import '../../gen/models/product.dart' as api;
import '../../gen/models/product_create.dart';
import '../../gen/models/product_input.dart';
import '../../gen/models/product_source.dart' as api;
import '../../gen/products/products_client.dart';
import '../application/product_ports.dart';
import '../domain/product.dart';

/// [ProductsApi] over the generated products client. Request and response bodies are never logged
/// (CODE_QUALITY: security and privacy). A failed call becomes a [RemoteResult], never an exception (AD5).
class ApiProducts implements ProductsApi {
  const ApiProducts(this._client);

  final ProductsClient _client;

  @override
  Future<RemoteResult<List<Product>>> search(String query) => _guard(() async {
    final list = await _client.searchProducts(q: query);
    return [for (final p in list.items) ?_toProduct(p)];
  });

  @override
  Future<RemoteResult<List<Product>>> byBarcode(String code) =>
      _guard(() async {
        final list = await _client.getProductsByBarcode(code: code);
        return [for (final p in list.items) ?_toProduct(p)];
      });

  /// Updates the product on the server; when the server does not have it yet (404), creates it.
  @override
  Future<RemoteResult<void>> push(Product product) async {
    try {
      await _client.updateProduct(id: product.id, body: _toInput(product));
      return const RemoteOk(null);
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) return remoteFailure(e);
    }
    return _guard<void>(() async {
      await _client.createProduct(body: _toCreate(product));
    });
  }

  /// A product the server does not know (404) is as deleted as it can be.
  @override
  Future<RemoteResult<void>> delete(String id) async {
    try {
      await _client.deleteProduct(id: id);
      return const RemoteOk(null);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return const RemoteOk(null);
      return remoteFailure(e);
    }
  }

  Future<RemoteResult<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return RemoteOk(await call());
    } on DioException catch (e) {
      return remoteFailure(e);
    }
  }

  /// Null for a product whose source or unit this app version does not know (the generated enums
  /// parse unknown values as `$unknown`); such a product is left out of the list.
  static Product? _toProduct(api.Product p) {
    final source = switch (p.source) {
      api.ProductSource.off => ProductSource.off,
      api.ProductSource.own => ProductSource.own,
      api.ProductSource.$unknown => null,
    };
    final unit = switch (p.baseUnit) {
      api.BaseUnit.g => ProductUnit.g,
      api.BaseUnit.ml => ProductUnit.ml,
      api.BaseUnit.$unknown => null,
    };
    if (source == null || unit == null) return null;
    return Product(
      id: p.id,
      source: source,
      name: p.name,
      brand: p.brand,
      barcode: p.barcode,
      unit: unit,
      kcalPer100: p.kcalPer100,
      proteinPer100: p.proteinPer100,
      fatPer100: p.fatPer100,
      carbsPer100: p.carbsPer100,
      servingSize: p.servingSize,
      isShared: p.isShared,
      isMine: p.isMine,
      updatedAt: p.updatedAt,
    );
  }

  static api.BaseUnit _unit(ProductUnit unit) => switch (unit) {
    ProductUnit.g => api.BaseUnit.g,
    ProductUnit.ml => api.BaseUnit.ml,
  };

  static ProductInput _toInput(Product p) => ProductInput(
    name: p.name,
    brand: p.brand,
    barcode: p.barcode,
    baseUnit: _unit(p.unit),
    kcalPer100: p.kcalPer100,
    proteinPer100: p.proteinPer100,
    fatPer100: p.fatPer100,
    carbsPer100: p.carbsPer100,
    servingSize: p.servingSize,
    isShared: p.isShared,
  );

  static ProductCreate _toCreate(Product p) => ProductCreate(
    id: p.id,
    name: p.name,
    brand: p.brand,
    barcode: p.barcode,
    baseUnit: _unit(p.unit),
    kcalPer100: p.kcalPer100,
    proteinPer100: p.proteinPer100,
    fatPer100: p.fatPer100,
    carbsPer100: p.carbsPer100,
    servingSize: p.servingSize,
    isShared: p.isShared,
  );
}

/// What a failed API call means: no connection or timeout is [RemoteOffline] (it may work later);
/// any answer from the server is [RemoteFailed]. Chosen from the Dio type, never from message text.
RemoteResult<T> remoteFailure<T>(DioException e) => switch (e.type) {
  DioExceptionType.connectionTimeout ||
  DioExceptionType.sendTimeout ||
  DioExceptionType.receiveTimeout ||
  DioExceptionType.connectionError => const RemoteOffline(),
  _ => const RemoteFailed(),
};
