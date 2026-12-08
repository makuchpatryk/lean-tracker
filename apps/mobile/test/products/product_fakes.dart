import 'dart:async';

import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/product.dart';

Product ownProduct({
  String id = 'p1',
  String name = 'Skyr',
  String? barcode,
  bool isShared = false,
  bool isMine = true,
  DateTime? deletedAt,
}) => Product(
  id: id,
  source: ProductSource.own,
  name: name,
  barcode: barcode,
  unit: ProductUnit.g,
  kcalPer100: 63,
  proteinPer100: 11,
  fatPer100: 0.2,
  carbsPer100: 4,
  isShared: isShared,
  isMine: isMine,
  updatedAt: DateTime.utc(2026, 12, 1),
  deletedAt: deletedAt,
);

Product offProduct({
  String name = 'Off skyr',
  String barcode = '5901234123457',
}) => Product(
  id: 'off-$barcode',
  source: ProductSource.off,
  name: name,
  barcode: barcode,
  unit: ProductUnit.g,
  kcalPer100: 52,
  proteinPer100: 1,
  fatPer100: 2,
  carbsPer100: 3,
  updatedAt: DateTime.utc(2026, 12, 1),
);

/// In-memory [LocalProducts]. [searchResult] and [barcodeResult] are what the search and lookup
/// return; own products live in [own].
class FakeLocalProducts implements LocalProducts {
  FakeLocalProducts({
    this.searchResult = const [],
    this.barcodeResult = const [],
    List<Product> own = const [],
    this.failSave = false,
  }) {
    for (final p in own) {
      this.own[p.id] = p;
    }
  }

  List<Product> searchResult;
  List<Product> barcodeResult;
  final own = <String, Product>{};
  bool failSave;
  final queries = <String>[];

  @override
  Future<List<Product>> search(String query) async {
    queries.add(query);
    return searchResult;
  }

  @override
  Future<List<Product>> byBarcode(String code) async => barcodeResult;

  @override
  Future<Product?> findOwn(String id) async {
    final p = own[id];
    return p == null || p.deletedAt != null ? null : p;
  }

  @override
  Future<List<Product>> ownWithBarcode(String code) async => [
    for (final p in own.values)
      if (p.barcode == code && p.deletedAt == null) p,
  ];

  @override
  Future<LocalSave> saveOwn(Product product) async {
    if (failSave) return const LocalSaveFailed();
    own[product.id] = product;
    return const LocalSaved();
  }
}

/// A [ProductsApi] that answers with the configured results and records writes.
class FakeProductsApi implements ProductsApi {
  FakeProductsApi({
    this.searchResult = const RemoteOk([]),
    this.barcodeResult = const RemoteOk([]),
  });

  RemoteResult<List<Product>> searchResult;
  RemoteResult<List<Product>> barcodeResult;
  final pushed = <Product>[];
  final deleted = <String>[];
  final queries = <String>[];

  /// When set, [push] and [delete] record the call and then wait for it: a slow network.
  Completer<void>? hold;

  @override
  Future<RemoteResult<List<Product>>> search(String query) async {
    queries.add(query);
    return searchResult;
  }

  @override
  Future<RemoteResult<List<Product>>> byBarcode(String code) async =>
      barcodeResult;

  @override
  Future<RemoteResult<void>> push(Product product) async {
    pushed.add(product);
    await hold?.future;
    return const RemoteOk(null);
  }

  @override
  Future<RemoteResult<void>> delete(String id) async {
    deleted.add(id);
    await hold?.future;
    return const RemoteOk(null);
  }
}
