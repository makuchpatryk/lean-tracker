import 'package:drift/drift.dart';

/// The queries every Drift [SyncSource] runs on its own table: count and list the rows that wait for the
/// server, mark one as taken, delete one or all (FR-013). A source passes its table with the four columns
/// the queries need and keeps what is its own: the JSON mapping, the validation of remote rows and how a
/// remote row is written. Every query filters by `user_id` (BR-001). The module imports no feature module
/// (ARCHITECTURE AD4).
class DriftSyncRows<T extends Table, D> {
  DriftSyncRows({
    required this._db,
    required this._table,
    required this._userId,
    required this._userIdColumn,
    required this._pendingColumn,
    required this._keyColumn,
    required this._updatedAtColumn,
  });

  final GeneratedDatabase _db;
  final TableInfo<T, D> _table;
  final String _userId;
  final GeneratedColumn<String> Function(T table) _userIdColumn;
  final GeneratedColumn<bool> Function(T table) _pendingColumn;
  final GeneratedColumn<String> Function(T table) _keyColumn;
  final GeneratedColumn<DateTime> Function(T table) _updatedAtColumn;

  Expression<bool> _isPending(T t) =>
      _userIdColumn(t).equals(_userId) & _pendingColumn(t).equals(true);

  /// The number of pending rows, again whenever it changes.
  Stream<int> watchPendingCount() {
    final count = _keyColumn(_table.asDslTable).count();
    final query = _db.selectOnly(_table)
      ..addColumns([count])
      ..where(_isPending(_table.asDslTable));
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  /// At most [limit] pending rows, oldest change first, the key breaking ties.
  Future<List<D>> pending(int limit) {
    final query = _db.select(_table)
      ..where(_isPending)
      ..orderBy([
        (t) => OrderingTerm.asc(_updatedAtColumn(t)),
        (t) => OrderingTerm.asc(_keyColumn(t)),
      ])
      ..limit(limit);
    return query.get();
  }

  /// The keys of every pending row.
  Future<Set<String>> pendingKeys() async {
    final key = _keyColumn(_table.asDslTable);
    final query = _db.selectOnly(_table)
      ..addColumns([key])
      ..where(_isPending(_table.asDslTable));
    return {for (final row in await query.get()) row.read(key)!};
  }

  /// Marks the row [key] as taken by the server, but only when it still has [updatedAt]: a row the user
  /// changed meanwhile stays pending.
  Future<void> markSynced(String key, DateTime updatedAt) async {
    await (_db.update(_table)..where(
          (t) =>
              _userIdColumn(t).equals(_userId) &
              _keyColumn(t).equals(key) &
              _updatedAtColumn(t).equals(updatedAt),
        ))
        .write(
          RawValuesInsertable<D>({
            _pendingColumn(_table.asDslTable).name: const Constant(false),
          }),
        );
  }

  /// Deletes the row [key].
  Future<void> delete(String key) async {
    await (_db.delete(_table)..where(
          (t) => _userIdColumn(t).equals(_userId) & _keyColumn(t).equals(key),
        ))
        .go();
  }

  /// Deletes every row of the user.
  Future<void> clear() async {
    await (_db.delete(
      _table,
    )..where((t) => _userIdColumn(t).equals(_userId))).go();
  }
}
