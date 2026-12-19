import 'package:drift/drift.dart';

import '../../kernel/local_date.dart';
import '../application/sync_state_store.dart';
import '../domain/sync_state.dart';
import 'sync_tables.drift.dart';

/// [SyncStateStore] over the device database; every query filters by `user_id`.
class DriftSyncStateStore implements SyncStateStore {
  DriftSyncStateStore(this._db, this._userId)
    : _states = $SyncStatesTable(_db),
      _days = $SyncFetchedDaysTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $SyncStatesTable _states;
  final $SyncFetchedDaysTable _days;

  @override
  Future<SyncState> load() async {
    final row = await _select().getSingleOrNull();
    return row == null ? const SyncState() : _toState(row);
  }

  @override
  Future<void> update(SyncState Function(SyncState state) change) =>
      _db.transaction(() async => save(change(await load())));

  @override
  Stream<SyncState> watch() => _select().watchSingleOrNull().map(
    (row) => row == null ? const SyncState() : _toState(row),
  );

  @override
  Future<void> save(SyncState state) => _db
      .into(_states)
      .insertOnConflictUpdate(
        SyncStatesCompanion.insert(
          userId: _userId,
          cursor: Value(state.cursor),
          lastSyncAt: Value(state.lastSyncAt),
          historyFrom: Value(state.historyFrom?.toIso()),
          historyComplete: Value(state.historyComplete),
          fullPullPending: Value(state.fullPullPending),
          initialPullDone: Value(state.initialPullDone),
          failedCount: Value(state.failedCount),
        ),
      );

  @override
  Future<Set<LocalDate>> fetchedDays(LocalDate from, LocalDate to) async {
    final rows =
        await (_db.select(_days)..where(
              (t) =>
                  t.userId.equals(_userId) &
                  t.date.isBiggerOrEqualValue(from.toIso()) &
                  t.date.isSmallerOrEqualValue(to.toIso()),
            ))
            .get();
    return {for (final row in rows) ?LocalDate.parseIso(row.date)};
  }

  @override
  Future<void> addFetchedDays(LocalDate from, LocalDate to) async {
    await _db.batch((batch) {
      for (var d = from; d.compareTo(to) <= 0; d = d.addDays(1)) {
        batch.insert(
          _days,
          SyncFetchedDaysCompanion.insert(userId: _userId, date: d.toIso()),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  /// A Drift transaction: the writes of the sources, which run on the same database object, join it.
  @override
  Future<T> atomically<T>(Future<T> Function() action) =>
      _db.transaction(action);

  @override
  Future<void> clear() async {
    await (_db.delete(_states)..where((t) => t.userId.equals(_userId))).go();
    await (_db.delete(_days)..where((t) => t.userId.equals(_userId))).go();
  }

  SimpleSelectStatement<$SyncStatesTable, SyncStateRow> _select() =>
      _db.select(_states)..where((t) => t.userId.equals(_userId));

  SyncState _toState(SyncStateRow row) => SyncState(
    cursor: row.cursor,
    lastSyncAt: row.lastSyncAt,
    historyFrom: row.historyFrom == null
        ? null
        : LocalDate.parseIso(row.historyFrom!),
    historyComplete: row.historyComplete,
    fullPullPending: row.fullPullPending,
    initialPullDone: row.initialPullDone,
    failedCount: row.failedCount,
  );
}
