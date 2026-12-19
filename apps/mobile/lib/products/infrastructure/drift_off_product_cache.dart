import 'package:drift/drift.dart';

import '../../kernel/limits/limits.dart';
import '../application/product_ports.dart';
import '../domain/product.dart';
import 'off_products_table.drift.dart';

/// [OffProductCache] over the device database (AD13). One instance serves one user: every query filters
/// by `user_id` (BR-001). Drift and SQLite errors never cross outward (AD5): a write that fails is lost,
/// a read that fails finds nothing.
class DriftOffProductCache implements OffProductCache {
  DriftOffProductCache(this._db, this._userId, {this.limit = offCacheLimit})
    : _table = $OffProductsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $OffProductsTable _table;

  /// How many rows the cache may hold before it drops the oldest; tests use a small one.
  final int limit;

  @override
  Future<void> saveAll(List<Product> products, {required DateTime now}) =>
      _write(products, now: now, logged: false);

  @override
  Future<void> markLogged(Product product, {required DateTime now}) =>
      _write([product], now: now, logged: true);

  @override
  Future<List<Product>> search(String query) async {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    try {
      final rows =
          await (_db.select(_table)
                ..where(
                  (t) =>
                      t.userId.equals(_userId) &
                      t.searchName.like(
                        '%${_escapeLike(needle)}%',
                        escapeChar: r'\',
                      ),
                )
                ..orderBy([(t) => OrderingTerm.desc(t.usedAt)])
                ..limit(Limits.searchResultLimit))
              .get();
      return [for (final row in rows) _toProduct(row)];
    } on Exception {
      return const [];
    }
  }

  @override
  Future<Product?> byBarcode(String code) async {
    try {
      final row =
          await (_db.select(_table)..where(
                (t) => t.userId.equals(_userId) & t.barcode.equals(code),
              ))
              .getSingleOrNull();
      return row == null ? null : _toProduct(row);
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await (_db.delete(_table)..where((t) => t.userId.equals(_userId))).go();
    } on Exception {
      // Nothing to report: the next sign-in finds the rows of its own user only.
    }
  }

  /// Upserts [products] and trims the cache in one transaction, so searches that run side by side never
  /// leave a half-written state. A [logged] write marks the rows; a plain one keeps a mark that is
  /// already there.
  Future<void> _write(
    List<Product> products, {
    required DateTime now,
    required bool logged,
  }) async {
    final cacheable = [
      for (final p in products)
        if (p.source == ProductSource.off && p.barcode != null) p,
    ];
    if (cacheable.isEmpty) return;
    try {
      await _db.transaction(() async {
        for (final product in cacheable) {
          await _upsert(product, now: now, logged: logged);
        }
        await _trim();
      });
    } on Exception {
      // The cache is best effort (AD5).
    }
  }

  Future<void> _upsert(
    Product product, {
    required DateTime now,
    required bool logged,
  }) async {
    final barcode = product.barcode!;
    final values = OffProductsCompanion(
      id: Value(product.id),
      name: Value(product.name),
      brand: Value(product.brand),
      baseUnit: Value(product.unit.name),
      kcalPer100: Value(product.kcalPer100),
      proteinPer100: Value(product.proteinPer100),
      fatPer100: Value(product.fatPer100),
      carbsPer100: Value(product.carbsPer100),
      servingSize: Value(product.servingSize),
      searchName: Value(_searchName(product)),
      usedAt: Value(now),
      logged: logged ? const Value(true) : const Value.absent(),
    );
    await _db
        .into(_table)
        .insert(
          values.copyWith(userId: Value(_userId), barcode: Value(barcode)),
          onConflict: DoUpdate((_) => values),
        );
  }

  /// Drops the rows beyond [limit], the ones used longest ago first, but never a logged product or one
  /// that is a live favorite or recent of this user (their keys are `off:{barcode}`).
  Future<void> _trim() async {
    final count = _table.barcode.count();
    final total =
        await (_db.selectOnly(_table)
              ..addColumns([count])
              ..where(_table.userId.equals(_userId)))
            .map((row) => row.read(count) ?? 0)
            .getSingle();
    final excess = total - limit;
    if (excess <= 0) return;
    await _db.customUpdate(
      'DELETE FROM off_products WHERE rowid IN ('
      'SELECT rowid FROM off_products WHERE user_id = ? AND logged = 0 '
      "AND 'off:' || barcode NOT IN "
      '(SELECT product_key FROM favorites WHERE user_id = ? AND deleted_at IS NULL) '
      "AND 'off:' || barcode NOT IN "
      '(SELECT product_key FROM recents WHERE user_id = ?) '
      'ORDER BY used_at ASC LIMIT ?)',
      variables: [
        Variable<String>(_userId),
        Variable<String>(_userId),
        Variable<String>(_userId),
        Variable<int>(excess),
      ],
      updates: {_table},
    );
  }

  /// Name and brand in lower case, written here because SQLite's LIKE ignores case only for ASCII.
  static String _searchName(Product product) {
    final brand = product.brand;
    return '${product.name} ${brand ?? ''}'.trim().toLowerCase();
  }

  /// Makes `%`, `_` and `\` literal in a LIKE pattern that uses `\` as its escape character.
  static String _escapeLike(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');

  Product _toProduct(OffProductRow row) => Product(
    id: row.id,
    source: ProductSource.off,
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
    // Drift reads times back as local time; the domain holds UTC.
    updatedAt: row.usedAt.toUtc(),
  );
}
