import 'package:drift/drift.dart';

import '../application/product_ports.dart';
import '../domain/product.dart';
import 'favorites_table.drift.dart';
import 'own_product_filter.dart';
import 'own_products_table.drift.dart';
import 'product_snapshot_codec.dart';
import 'recents_table.drift.dart';

/// [LocalProducts] over the device database. One instance serves one user: every query filters by
/// `user_id`, and a write cannot overwrite another user's row (BR-001). The user's own products,
/// favorites and recents are few, so they are loaded and matched in Dart: that keeps the match
/// case-insensitive for Polish letters, which SQLite's LIKE is not.
class DriftLocalProducts implements LocalProducts {
  DriftLocalProducts(this._db, this._userId)
    : _own = $OwnProductsTable(_db),
      _favorites = $FavoriteProductsTable(_db),
      _recents = $RecentProductsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $OwnProductsTable _own;
  final $FavoriteProductsTable _favorites;
  final $RecentProductsTable _recents;

  @override
  Future<List<Product>> search(String query) async {
    final needle = query.toLowerCase();
    bool matches(Product p) => p.name.toLowerCase().contains(needle);
    final own = await _ownProducts();
    final found = [
      ..._fresh(await _favoriteProducts(), own).where(matches),
      ..._fresh(await _recentProducts(), own).where(matches),
      ...own.where(matches),
    ];
    return _withoutDuplicates(found);
  }

  @override
  Future<List<Product>> byBarcode(String code) async {
    bool matches(Product p) => p.barcode == code;
    final own = await _ownProducts();
    final found = [
      ...own.where(matches),
      ..._fresh(await _favoriteProducts(), own).where(matches),
      ..._fresh(await _recentProducts(), own).where(matches),
    ];
    return _withoutDuplicates(found);
  }

  /// A favorite or recent is a snapshot. When it is one of the user's own products the row of
  /// `own_products` is newer than the snapshot (an edit not yet sent, or not yet copied into it), so the
  /// product is taken from there: an own product always shows the values of this device (R3).
  List<Product> _fresh(List<Product> snapshots, List<Product> own) {
    final byId = {for (final p in own) p.id: p};
    return [
      for (final p in snapshots)
        if (p.source == ProductSource.own) byId[p.id] ?? p else p,
    ];
  }

  @override
  Future<Product?> findOwn(String id) async {
    final row =
        await (_db.select(_own)..where(
              (t) =>
                  t.id.equals(id) &
                  t.userId.equals(_userId) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    return row == null ? null : _toProduct(row);
  }

  @override
  Future<bool> isDeletedOwn(String id) async {
    final row =
        await (_db.select(_own)..where(
              (t) =>
                  t.id.equals(id) &
                  t.userId.equals(_userId) &
                  t.deletedAt.isNotNull(),
            ))
            .getSingleOrNull();
    return row != null;
  }

  @override
  Future<List<Product>> ownWithBarcode(String code) async => [
    for (final p in await _ownProducts())
      if (p.barcode == code) p,
  ];

  @override
  Future<LocalSave> saveOwn(Product product) async {
    final companion = OwnProductsCompanion.insert(
      id: product.id,
      userId: _userId,
      name: product.name,
      brand: Value(product.brand),
      barcode: Value(product.barcode),
      baseUnit: product.unit.name,
      kcalPer100: product.kcalPer100,
      proteinPer100: product.proteinPer100,
      fatPer100: product.fatPer100,
      carbsPer100: product.carbsPer100,
      servingSize: Value(product.servingSize),
      isShared: Value(product.isShared),
      updatedAt: product.updatedAt,
      deletedAt: Value(product.deletedAt),
      // Every local write is a change the server has not seen (FR-013); sync clears it.
      pending: const Value(true),
    );
    try {
      // A row with this id that belongs to another user matches the conflict but not the `where`, so
      // it is kept as it is (BR-001).
      await _db
          .into(_own)
          .insert(
            companion,
            onConflict: DoUpdate(
              (_) => companion,
              where: (old) => old.userId.equals(_userId),
            ),
          );
      return const LocalSaved();
    } on Exception {
      // Drift and SQLite errors never cross outward (AD5).
      return const LocalSaveFailed();
    }
  }

  Future<List<Product>> _ownProducts() async {
    final rows =
        await (_db.select(_own)
              ..where((t) => t.userId.equals(_userId) & t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.name)]))
            .get();
    return [for (final row in rows) _toProduct(row)];
  }

  Future<List<Product>> _favoriteProducts() async {
    final rows =
        await (_db.select(_favorites)
              ..where(
                (t) =>
                    t.userId.equals(_userId) &
                    t.deletedAt.isNull() &
                    notOfDeletedOwnProduct(_db, _userId, t.productKey),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
    return [
      for (final row in rows)
        ?decodeSnapshot(
          row.productKey,
          row.productSnapshot,
          row.updatedAt.toUtc(),
        ),
    ];
  }

  Future<List<Product>> _recentProducts() async {
    final rows =
        await (_db.select(_recents)
              ..where(
                (t) =>
                    t.userId.equals(_userId) &
                    notOfDeletedOwnProduct(_db, _userId, t.productKey),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.lastUsedAt)]))
            .get();
    return [
      for (final row in rows)
        ?decodeSnapshot(row.productKey, row.productSnapshot, row.lastUsedAt),
    ];
  }

  /// Keeps the first product of each key, so a favorite that is also recent or own appears once.
  List<Product> _withoutDuplicates(List<Product> products) {
    final seen = <String>{};
    return [
      for (final p in products)
        if (seen.add(p.key)) p,
    ];
  }

  Product _toProduct(OwnProductRow row) => Product(
    id: row.id,
    source: ProductSource.own,
    name: row.name,
    brand: row.brand,
    barcode: row.barcode,
    // The database is an untrusted boundary: an unknown unit reads as grams.
    unit: ProductUnit.values.asNameMap()[row.baseUnit] ?? ProductUnit.g,
    kcalPer100: row.kcalPer100,
    proteinPer100: row.proteinPer100,
    fatPer100: row.fatPer100,
    carbsPer100: row.carbsPer100,
    servingSize: row.servingSize,
    isShared: row.isShared,
    isMine: true,
    // Drift reads times back as local time; the domain holds UTC.
    updatedAt: row.updatedAt.toUtc(),
    deletedAt: row.deletedAt?.toUtc(),
  );
}
