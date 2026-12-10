import 'dart:convert';

import 'package:drift/drift.dart';

import '../../gen/models/sync_recent.dart';
import '../../kernel/limits/limits.dart';
import '../../sync/sync.dart';
import '../domain/product.dart';
import '../domain/recent_product.dart';
import 'drift_favorites_recents.dart';
import 'drift_favorites_sync_source.dart';
import 'recents_table.drift.dart';

/// The recent products of one user as a [SyncSource] (FR-009, FR-013). The timestamp is `last_used_at`.
/// A recent has no tombstone: the server keeps the 20 newest per user and so does the phone after every
/// pull, so the list is the same everywhere. Every query filters by `user_id` (BR-001).
class DriftRecentsSyncSource implements SyncSource {
  DriftRecentsSyncSource(this._db, this._userId)
    : _table = $RecentProductsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $RecentProductsTable _table;

  @override
  String get collection => 'recents';

  Expression<bool> _pending($RecentProductsTable t) =>
      t.userId.equals(_userId) & t.pending.equals(true);

  @override
  Stream<int> watchPendingCount() {
    final count = _table.productKey.count();
    final query = _db.selectOnly(_table)
      ..addColumns([count])
      ..where(_pending(_table));
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  @override
  Future<List<SyncRecord>> pending(int limit) async {
    final query = _db.select(_table)
      ..where(_pending)
      ..orderBy([
        (t) => OrderingTerm.asc(t.lastUsedAt),
        (t) => OrderingTerm.asc(t.productKey),
      ])
      ..limit(limit);
    return [
      for (final row in await query.get())
        SyncRecord(
          key: row.productKey,
          updatedAt: row.lastUsedAt.toUtc(),
          json: _toJson(row),
        ),
    ];
  }

  @override
  Future<Set<String>> pendingKeys() async {
    final query = _db.selectOnly(_table)
      ..addColumns([_table.productKey])
      ..where(_pending(_table));
    return {for (final row in await query.get()) row.read(_table.productKey)!};
  }

  @override
  String? keyOf(Map<String, Object?> json) => _parse(json)?.productKey;

  @override
  Future<void> markSynced(String key, DateTime updatedAt) async {
    await (_db.update(_table)..where(
          (t) =>
              t.productKey.equals(key) &
              t.userId.equals(_userId) &
              t.lastUsedAt.equals(updatedAt),
        ))
        .write(const RecentProductsCompanion(pending: Value(false)));
  }

  /// Writes the recent and trims the list to the 20 newest, like the server.
  @override
  Future<void> applyRemote(Map<String, Object?> json) async {
    final wire = _parse(json);
    if (wire == null) return;
    await _db.transaction(() async {
      await _db
          .into(_table)
          .insert(
            RecentProductsCompanion.insert(
              userId: _userId,
              productKey: wire.productKey,
              productSnapshot: jsonEncode(wire.productSnapshot),
              lastQuantity: wire.lastQuantity,
              lastUnit: wire.lastUnit,
              lastUsedAt: wire.lastUsedAt.toUtc(),
              pending: const Value(false),
            ),
            mode: InsertMode.insertOrReplace,
          );
      await trimRecents(_db, _userId, recentsLimit);
    });
  }

  @override
  Future<void> discard(String key) async {
    await (_db.delete(
      _table,
    )..where((t) => t.productKey.equals(key) & t.userId.equals(_userId))).go();
  }

  @override
  Future<void> clear() async {
    await (_db.delete(_table)..where((t) => t.userId.equals(_userId))).go();
  }

  Map<String, Object?> _toJson(RecentRow row) => SyncRecent(
    productKey: row.productKey,
    productSnapshot: _snapshotOf(row.productSnapshot),
    lastQuantity: row.lastQuantity,
    lastUnit: row.lastUnit,
    lastUsedAt: row.lastUsedAt.toUtc(),
  ).toJson();

  static Map<String, Object?> _snapshotOf(String stored) {
    try {
      final data = jsonDecode(stored);
      if (data is Map<String, Object?>) return data;
    } on FormatException {
      // Falls through: the recent is sent without a usable snapshot.
    }
    return const {};
  }

  /// A valid remote recent, or null. The input is untrusted: the contract's shape, a product key, a
  /// snapshot object of a sane size, a quantity as BR-003 allows and a known unit.
  static SyncRecent? _parse(Map<String, Object?> json) {
    final SyncRecent wire;
    try {
      wire = SyncRecent.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    final snapshot = wire.productSnapshot;
    final valid =
        isProductKey(wire.productKey) &&
        snapshot is Map<String, Object?> &&
        jsonEncode(snapshot).length <= maxSnapshotLength &&
        wire.lastQuantity.isFinite &&
        wire.lastQuantity >= Limits.quantityMin &&
        wire.lastQuantity <= Limits.quantityMax &&
        RecentUnit.values.asNameMap().containsKey(wire.lastUnit);
    return valid ? wire : null;
  }
}
