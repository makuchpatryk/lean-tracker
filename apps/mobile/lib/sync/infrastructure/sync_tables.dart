import 'package:drift/drift.dart';

/// Device table of the sync state, one row per user (FR-013). `history_from` is an ISO date. The user id
/// is part of every row, so one user's state is never read as another's (BR-001).
@DataClassName('SyncStateRow')
class SyncStates extends Table {
  @override
  String get tableName => 'sync_state';

  TextColumn get userId => text()();
  IntColumn get cursor => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastSyncAt => dateTime().nullable()();
  TextColumn get historyFrom => text().nullable()();
  BoolColumn get historyComplete =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get fullPullPending =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get initialPullDone =>
      boolean().withDefault(const Constant(false))();
  IntColumn get failedCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {userId};
}

/// Days older than the first window that were fetched on demand (FR-013). `date` is an ISO date.
@DataClassName('SyncFetchedDayRow')
class SyncFetchedDays extends Table {
  @override
  String get tableName => 'sync_fetched_days';

  TextColumn get userId => text()();
  TextColumn get date => text()();

  @override
  Set<Column> get primaryKey => {userId, date};
}
