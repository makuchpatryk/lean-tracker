import 'dart:convert';

import 'package:drift/drift.dart';

import '../../gen/models/sync_favorite.dart';
import '../../kernel/limits/limits.dart';
import '../../sync/sync.dart';
import 'favorites_table.drift.dart';

/// The favorites of one user as a [SyncSource] (FR-009, FR-013). A favorite is identified by its product
/// key, not by its id: the server has one row per key and a pulled row overwrites the local row of the
/// same key (D-77). Every query filters by `user_id` (BR-001).
class DriftFavoritesSyncSource implements SyncSource {
  DriftFavoritesSyncSource(this._db, this._userId)
    : _table = $FavoriteProductsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $FavoriteProductsTable _table;

  @override
  String get collection => 'favorites';

  late final _rows = DriftSyncRows<$FavoriteProductsTable, FavoriteRow>(
    db: _db,
    table: _table,
    userId: _userId,
    userIdColumn: (t) => t.userId,
    pendingColumn: (t) => t.pending,
    keyColumn: (t) => t.productKey,
    updatedAtColumn: (t) => t.updatedAt,
  );

  @override
  Stream<int> watchPendingCount() => _rows.watchPendingCount();

  @override
  Future<List<SyncRecord>> pending(int limit) async => [
    for (final row in await _rows.pending(limit))
      SyncRecord(
        key: row.productKey,
        updatedAt: row.updatedAt.toUtc(),
        json: _toJson(row),
      ),
  ];

  @override
  Future<Set<String>> pendingKeys() => _rows.pendingKeys();

  @override
  String? keyOf(Map<String, Object?> json) => _parse(json)?.productKey;

  @override
  Future<void> markSynced(String key, DateTime updatedAt) =>
      _rows.markSynced(key, updatedAt);

  /// Writes the favorite under its key: an existing row of the key is overwritten, id included.
  @override
  Future<void> applyRemote(Map<String, Object?> json) async {
    final wire = _parse(json);
    if (wire == null) return;
    final companion = FavoriteProductsCompanion.insert(
      id: wire.id,
      userId: _userId,
      productKey: wire.productKey,
      productSnapshot: jsonEncode(wire.productSnapshot),
      updatedAt: wire.updatedAt.toUtc(),
      deletedAt: Value(wire.deletedAt?.toUtc()),
      pending: const Value(false),
    );
    await _db.transaction(() async {
      // The key is the identity: drop a local row that holds the remote id under another key, which
      // would break the primary key.
      await (_db.delete(_table)..where(
            (t) =>
                t.id.equals(wire.id) &
                t.userId.equals(_userId) &
                t.productKey.equals(wire.productKey).not(),
          ))
          .go();
      await _db
          .into(_table)
          .insert(
            companion,
            onConflict: DoUpdate(
              (_) => companion,
              target: [_table.userId, _table.productKey],
            ),
          );
    });
  }

  @override
  Future<void> discard(String key) => _rows.delete(key);

  @override
  Future<void> clear() => _rows.clear();

  Map<String, Object?> _toJson(FavoriteRow row) => SyncFavorite(
    id: row.id,
    productKey: row.productKey,
    productSnapshot: _snapshotOf(row.productSnapshot),
    updatedAt: row.updatedAt.toUtc(),
    deletedAt: row.deletedAt?.toUtc(),
  ).toJson();

  /// The stored snapshot as a JSON object; a stored value that is not one is sent as an empty object.
  static Map<String, Object?> _snapshotOf(String stored) {
    try {
      final data = jsonDecode(stored);
      if (data is Map<String, Object?>) return data;
    } on FormatException {
      // Falls through: the favorite is sent without a usable snapshot.
    }
    return const {};
  }

  /// A valid remote favorite, or null. The input is untrusted: the contract's shape, a product key as
  /// the PRD defines it and a snapshot that is an object of a sane size.
  static SyncFavorite? _parse(Map<String, Object?> json) {
    final SyncFavorite wire;
    try {
      wire = SyncFavorite.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    final snapshot = wire.productSnapshot;
    final valid =
        wire.id.isNotEmpty &&
        isProductKey(wire.productKey) &&
        snapshot is Map<String, Object?> &&
        jsonEncode(snapshot).length <= maxSnapshotLength;
    return valid ? wire : null;
  }
}

/// A product key: `off:{barcode}` or `own:{id}`, within the contract's length.
bool isProductKey(String key) =>
    (key.startsWith('off:') || key.startsWith('own:')) &&
    key.length >= Limits.productKeyMin &&
    key.length <= Limits.productKeyMax;

/// The most characters of a snapshot's JSON the device takes from the server. The server caps it at 4096
/// bytes; this is a little more, so a limit change on the server does not cut data off.
const maxSnapshotLength = 8192;
