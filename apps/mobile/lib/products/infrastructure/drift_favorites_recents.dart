import 'package:drift/drift.dart';

import '../application/product_ports.dart';
import '../domain/product.dart';
import '../domain/recent_product.dart';
import 'favorites_table.drift.dart';
import 'own_product_filter.dart';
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
      ..where(
        (t) =>
            t.userId.equals(_userId) &
            t.deletedAt.isNull() &
            notOfDeletedOwnProduct(_db, _userId, t.productKey),
      )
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
            t.deletedAt.isNull() &
            notOfDeletedOwnProduct(_db, _userId, t.productKey),
      );
    return query.watch().map((rows) => rows.isNotEmpty).distinct();
  }

  Future<void> _update(String id, FavoriteProductsCompanion values) async {
    await (_db.update(_table)..where((t) => t.id.equals(id))).write(values);
  }

  @override
  Future<FavoriteToggle> toggle(
    Product product, {
    required String id,
    required DateTime now,
  }) async {
    try {
      // Read and write in one transaction, so a double tap cannot leave two rows for one key. A key has
      // one row for ever (the identity in sync, D-77): un-marking tombstones it and marking again brings
      // the same row back.
      return await _db.transaction(() async {
        final row =
            await (_db.select(_table)..where(
                  (t) =>
                      t.userId.equals(_userId) &
                      t.productKey.equals(product.key),
                ))
                .getSingleOrNull();
        if (row != null && row.deletedAt == null) {
          await _update(
            row.id,
            FavoriteProductsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
              pending: const Value(true),
            ),
          );
          return FavoriteToggle.removed;
        }
        if (row != null) {
          await _update(
            row.id,
            FavoriteProductsCompanion(
              productSnapshot: Value(encodeSnapshot(product)),
              deletedAt: const Value<DateTime?>(null),
              updatedAt: Value(now),
              pending: const Value(true),
            ),
          );
          return FavoriteToggle.added;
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
      ..where(
        (t) =>
            t.userId.equals(_userId) &
            notOfDeletedOwnProduct(_db, _userId, t.productKey),
      )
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
                pending: const Value(true),
              ),
              mode: InsertMode.insertOrReplace,
            );
        await trimRecents(_db, _userId, limit);
      });
      return const RecentSaved();
    } on Exception {
      return const RecentNotSaved();
    }
  }

  static final _newestFirst = _recentsNewestFirst;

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

/// Last used first; a tie goes to the smaller key, so the trim is deterministic (Q4) and the same on the
/// server (`RecentsStore.AfterPush`).
final List<OrderingTerm Function($RecentProductsTable)> _recentsNewestFirst = [
  (t) => OrderingTerm.desc(t.lastUsedAt),
  (t) => OrderingTerm.asc(t.productKey),
];

/// Keeps the [limit] newest recents of [userId] and deletes the rest. Used after a local use of a
/// product and after recents arrive from the server, so every device ends with the same list (FR-013).
Future<void> trimRecents(GeneratedDatabase db, String userId, int limit) async {
  final table = $RecentProductsTable(db);
  final keys =
      await (db.select(table)
            ..where((t) => t.userId.equals(userId))
            ..orderBy(_recentsNewestFirst))
          .map((row) => row.productKey)
          .get();
  final dropped = keys.skip(limit).toList();
  if (dropped.isEmpty) return;
  await (db.delete(
    table,
  )..where((t) => t.userId.equals(userId) & t.productKey.isIn(dropped))).go();
}
