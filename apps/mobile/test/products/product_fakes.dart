import 'dart:async';

import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';

Product ownProduct({
  String id = 'p1',
  String name = 'Skyr',
  String? barcode,
  double? servingSize,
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
  servingSize: servingSize,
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
  Future<bool> isDeletedOwn(String id) async => own[id]?.deletedAt != null;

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

/// A [ProductsApi] that answers with the configured results; [offUnavailable] is the flag of every
/// answer that is [RemoteOk].
class FakeProductsApi implements ProductsApi {
  FakeProductsApi({
    this.searchResult = const RemoteOk([]),
    this.barcodeResult = const RemoteOk([]),
    this.offUnavailable = false,
    this.error,
  });

  /// When set, a search waits for it: the API has not answered yet.
  Completer<void>? gate;

  /// When set, every call throws it (an adapter that broke the rule of AD5).
  Object? error;
  RemoteResult<List<Product>> searchResult;
  RemoteResult<List<Product>> barcodeResult;
  bool offUnavailable;
  final queries = <String>[];

  @override
  Future<RemoteResult<RemoteProducts>> search(String query) async {
    queries.add(query);
    await gate?.future;
    if (error != null) throw error!;
    return _answer(searchResult);
  }

  @override
  Future<RemoteResult<RemoteProducts>> byBarcode(String code) async {
    if (error != null) throw error!;
    return _answer(barcodeResult);
  }

  RemoteResult<RemoteProducts> _answer(RemoteResult<List<Product>> result) =>
      switch (result) {
        RemoteOk(:final value) => RemoteOk(
          RemoteProducts(value, offUnavailable: offUnavailable),
        ),
        RemoteOffline() => const RemoteOffline(),
        RemoteFailed() => const RemoteFailed(),
      };
}

/// In-memory [OffProductCache]: [saved] keeps what [saveAll] got, [logged] what [markLogged] got, and
/// [cached] is what [search] and [byBarcode] find (the name contains the query, case-insensitive).
class FakeOffProductCache implements OffProductCache {
  FakeOffProductCache({List<Product> cached = const []}) {
    this.cached.addAll(cached);
  }

  final cached = <Product>[];
  final saved = <Product>[];
  final logged = <Product>[];
  var cleared = false;
  final queries = <String>[];

  @override
  Future<void> saveAll(List<Product> products, {required DateTime now}) async {
    saved.addAll(products);
  }

  @override
  Future<void> markLogged(Product product, {required DateTime now}) async {
    logged.add(product);
  }

  @override
  Future<List<Product>> search(String query) async {
    queries.add(query);
    return [
      for (final p in cached)
        if (p.name.toLowerCase().contains(query.toLowerCase())) p,
    ];
  }

  @override
  Future<Product?> byBarcode(String code) async {
    for (final p in cached) {
      if (p.barcode == code) return p;
    }
    return null;
  }

  @override
  Future<void> clear() async {
    cleared = true;
    cached.clear();
  }
}

/// In-memory [FavoritesStore] with the semantics of the real one: toggling a live favorite removes it,
/// toggling again adds a new row. [calls] records what [toggle] got. [throwOnToggle] and [failToggle]
/// play a store error.
class FakeFavoritesStore implements FavoritesStore {
  FakeFavoritesStore({
    List<Product> favorites = const [],
    this.failToggle = false,
    this.throwOnToggle = false,
  }) {
    _live.addAll(favorites);
  }

  final _live = <Product>[];
  final _changes = StreamController<void>.broadcast();
  bool failToggle;
  bool throwOnToggle;
  final calls = <({String id, DateTime now})>[];

  List<Product> get favorites => List.unmodifiable(_live);

  @override
  Stream<List<Product>> watchFavorites() async* {
    yield favorites;
    await for (final _ in _changes.stream) {
      yield favorites;
    }
  }

  @override
  Stream<bool> watchIsFavorite(String key) =>
      watchFavorites().map((list) => list.any((p) => p.key == key)).distinct();

  @override
  Future<FavoriteToggle> toggle(
    Product product, {
    required String id,
    required DateTime now,
  }) async {
    if (throwOnToggle) throw Exception('store failed');
    if (failToggle) return FavoriteToggle.notSaved;
    calls.add((id: id, now: now));
    final had = _live.any((p) => p.key == product.key);
    if (had) {
      _live.removeWhere((p) => p.key == product.key);
    } else {
      _live.insert(0, product);
    }
    _changes.add(null);
    return had ? FavoriteToggle.removed : FavoriteToggle.added;
  }
}

/// In-memory [RecentsStore]. [records] keeps every call; [throwOnRecord] and [failRecord] play a store error.
class FakeRecentsStore implements RecentsStore {
  FakeRecentsStore({
    List<RecentProduct> recents = const [],
    this.failRecord = false,
    this.throwOnRecord = false,
  }) {
    _rows.addAll(recents);
  }

  final _rows = <RecentProduct>[];
  final _changes = StreamController<void>.broadcast();
  bool failRecord;
  bool throwOnRecord;
  final records =
      <
        ({
          Product product,
          double quantity,
          RecentUnit unit,
          DateTime now,
          int limit,
        })
      >[];

  List<RecentProduct> get recents => List.unmodifiable(_rows);

  @override
  Stream<List<RecentProduct>> watchRecents() async* {
    yield recents;
    await for (final _ in _changes.stream) {
      yield recents;
    }
  }

  @override
  Future<RecentSave> record(
    Product product, {
    required double quantity,
    required RecentUnit unit,
    required DateTime now,
    required int limit,
  }) async {
    if (throwOnRecord) throw Exception('store failed');
    if (failRecord) return const RecentNotSaved();
    records.add((
      product: product,
      quantity: quantity,
      unit: unit,
      now: now,
      limit: limit,
    ));
    _rows
      ..removeWhere((r) => r.product.key == product.key)
      ..insert(
        0,
        RecentProduct(
          product: product,
          quantity: quantity,
          unit: unit,
          usedAt: now,
        ),
      );
    if (_rows.length > limit) _rows.removeRange(limit, _rows.length);
    _changes.add(null);
    return const RecentSaved();
  }
}
