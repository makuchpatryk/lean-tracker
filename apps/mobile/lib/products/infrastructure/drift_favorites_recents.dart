import 'package:drift/drift.dart';

import '../application/product_ports.dart';
import '../domain/product.dart';
import '../domain/recent_product.dart';
import 'favorites_table.drift.dart';
import 'product_snapshot_codec.dart';
import 'recents_table.drift.dart';

/// [FavoritesStore] over the device database. One instance serves one user: every query filters by
/// `user_id` (BR-001). A favorite is stored as a snapshot, so it stays usable when the product changes
/// or disappears at the source; a row whose snapshot does not parse is skipped (untrusted boundary).
class DriftFavorites implements FavoritesStore {
  DriftFavorites(this._db, this._userId) : _table = $FavoriteProductsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $FavoriteProductsTable _table;

  @override
  Stream<List<Product>> watchFavorites() {
    final query = _db.select(_table)
      ..where((t) => t.userId.equals(_userId) & t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.updatedAt),
        (t) => OrderingTerm.asc(t.productKey),
      ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          ?decodeSnapshot(
            row.productKey,
            row.productSnapshot,
            row.updatedAt.toUtc(),
          ),
      ],
    );
  }

  @override
  Stream<bool> watchIsFavorite(String key) {
    final query = _db.select(_table)
      ..where(
        (t) =>
            t.userId.equals(_userId) &
            t.productKey.equals(key) &
            t.deletedAt.isNull(),
      );
    return query.watch().map((rows) => rows.isNotEmpty).distinct();
  }

  @override
  Future<FavoriteToggle> toggle(
    Product product, {
    required String id,
    required DateTime now,
  }) async {
    try {
      // Read and write in one transaction, so a double tap cannot leave two live rows for one key.
      return await _db.transaction(() async {
        Expression<bool> isLive($FavoriteProductsTable t) =>
            t.userId.equals(_userId) &
            t.productKey.equals(product.key) &
            t.deletedAt.isNull();
        final live = await (_db.select(_table)..where(isLive)).get();
        if (live.isNotEmpty) {
          // A soft delete keeps a tombstone for sync (D-68); marking again inserts a new row.
          await (_db.update(_table)..where(isLive)).write(
            FavoriteProductsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ),
          );
          return FavoriteToggle.removed;
        }
        await _db
            .into(_table)
            .insert(
              FavoriteProductsCompanion.insert(
                id: id,
                userId: _userId,
                productKey: product.key,
                productSnapshot: encodeSnapshot(product),
                updatedAt: now,
              ),
            );
        return FavoriteToggle.added;
      });
    } on Exception {
      // Drift and SQLite errors never cross outward (AD5).
      return FavoriteToggle.notSaved;
    }
  }
}

/// [RecentsStore] over the device database: one row per user and product key, at most `limit` rows per
/// user. Every query filters by `user_id` (BR-001).
class DriftRecents implements RecentsStore {
  DriftRecents(this._db, this._userId) : _table = $RecentProductsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $RecentProductsTable _table;

  @override
  Stream<List<RecentProduct>> watchRecents() {
    final query = _db.select(_table)
      ..where((t) => t.userId.equals(_userId))
      ..orderBy(_newestFirst);
    return query.watch().map(
      (rows) => [for (final row in rows) ?_toRecent(row)],
    );
  }

  @override
  Future<RecentSave> record(
    Product product, {
    required double quantity,
    required RecentUnit unit,
    required DateTime now,
    required int limit,
  }) async {
    try {
      // Upsert and trim together: a failure in between leaves the list as it was.
      await _db.transaction(() async {
        await _db
            .into(_table)
            .insert(
              RecentProductsCompanion.insert(
                userId: _userId,
                productKey: product.key,
                productSnapshot: encodeSnapshot(product),
                lastQuantity: quantity,
                lastUnit: unit.name,
                lastUsedAt: now,
              ),
              mode: InsertMode.insertOrReplace,
            );
        final keys =
            await (_db.select(_table)
                  ..where((t) => t.userId.equals(_userId))
                  ..orderBy(_newestFirst))
                .map((row) => row.productKey)
                .get();
        final dropped = keys.skip(limit).toList();
        if (dropped.isNotEmpty) {
          await (_db.delete(_table)..where(
                (t) => t.userId.equals(_userId) & t.productKey.isIn(dropped),
              ))
              .go();
        }
      });
      return const RecentSaved();
    } on Exception {
      return const RecentNotSaved();
    }
  }

  /// Last used first; a tie goes to the smaller key, so the trim is deterministic (Q4).
  static final List<OrderingTerm Function($RecentProductsTable)> _newestFirst =
      [
        (t) => OrderingTerm.desc(t.lastUsedAt),
        (t) => OrderingTerm.asc(t.productKey),
      ];

  /// The stored row as a recent, or null when it is not valid (untrusted boundary).
  RecentProduct? _toRecent(RecentRow row) {
    final unit = RecentUnit.values.asNameMap()[row.lastUnit];
    final usedAt = row.lastUsedAt.toUtc();
    final product = decodeSnapshot(row.productKey, row.productSnapshot, usedAt);
    if (unit == null || product == null) return null;
    return RecentProduct(
      product: product,
      quantity: row.lastQuantity,
      unit: unit,
      usedAt: usedAt,
    );
  }
}
