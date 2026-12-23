// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/sync/infrastructure/sync_tables.drift.dart' as i1;
import 'package:lean_tracker/sync/infrastructure/sync_tables.dart' as i2;
import 'package:drift/src/runtime/query_builder/query_builder.dart' as i3;

typedef $$SyncStatesTableCreateCompanionBuilder =
    i1.SyncStatesCompanion Function({
      required String userId,
      i0.Value<int> cursor,
      i0.Value<DateTime?> lastSyncAt,
      i0.Value<String?> historyFrom,
      i0.Value<bool> historyComplete,
      i0.Value<bool> fullPullPending,
      i0.Value<bool> initialPullDone,
      i0.Value<int> failedCount,
      i0.Value<int> rowid,
    });
typedef $$SyncStatesTableUpdateCompanionBuilder =
    i1.SyncStatesCompanion Function({
      i0.Value<String> userId,
      i0.Value<int> cursor,
      i0.Value<DateTime?> lastSyncAt,
      i0.Value<String?> historyFrom,
      i0.Value<bool> historyComplete,
      i0.Value<bool> fullPullPending,
      i0.Value<bool> initialPullDone,
      i0.Value<int> failedCount,
      i0.Value<int> rowid,
    });

class $$SyncStatesTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$SyncStatesTable> {
  $$SyncStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<DateTime> get lastSyncAt => $composableBuilder(
    column: $table.lastSyncAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get historyFrom => $composableBuilder(
    column: $table.historyFrom,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get historyComplete => $composableBuilder(
    column: $table.historyComplete,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get fullPullPending => $composableBuilder(
    column: $table.fullPullPending,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get initialPullDone => $composableBuilder(
    column: $table.initialPullDone,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<int> get failedCount => $composableBuilder(
    column: $table.failedCount,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $$SyncStatesTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$SyncStatesTable> {
  $$SyncStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<DateTime> get lastSyncAt => $composableBuilder(
    column: $table.lastSyncAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get historyFrom => $composableBuilder(
    column: $table.historyFrom,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get historyComplete => $composableBuilder(
    column: $table.historyComplete,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get fullPullPending => $composableBuilder(
    column: $table.fullPullPending,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get initialPullDone => $composableBuilder(
    column: $table.initialPullDone,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<int> get failedCount => $composableBuilder(
    column: $table.failedCount,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $$SyncStatesTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$SyncStatesTable> {
  $$SyncStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  i0.GeneratedColumn<int> get cursor =>
      $composableBuilder(column: $table.cursor, builder: (column) => column);

  i0.GeneratedColumn<DateTime> get lastSyncAt => $composableBuilder(
    column: $table.lastSyncAt,
    builder: (column) => column,
  );

  i0.GeneratedColumn<String> get historyFrom => $composableBuilder(
    column: $table.historyFrom,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get historyComplete => $composableBuilder(
    column: $table.historyComplete,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get fullPullPending => $composableBuilder(
    column: $table.fullPullPending,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get initialPullDone => $composableBuilder(
    column: $table.initialPullDone,
    builder: (column) => column,
  );

  i0.GeneratedColumn<int> get failedCount => $composableBuilder(
    column: $table.failedCount,
    builder: (column) => column,
  );
}

class $$SyncStatesTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.$SyncStatesTable,
          i1.SyncStateRow,
          i1.$$SyncStatesTableFilterComposer,
          i1.$$SyncStatesTableOrderingComposer,
          i1.$$SyncStatesTableAnnotationComposer,
          $$SyncStatesTableCreateCompanionBuilder,
          $$SyncStatesTableUpdateCompanionBuilder,
          (
            i1.SyncStateRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.$SyncStatesTable,
              i1.SyncStateRow
            >,
          ),
          i1.SyncStateRow,
          i0.PrefetchHooks Function()
        > {
  $$SyncStatesTableTableManager(
    i0.GeneratedDatabase db,
    i1.$SyncStatesTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$$SyncStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$$SyncStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$$SyncStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> userId = const i0.Value.absent(),
                i0.Value<int> cursor = const i0.Value.absent(),
                i0.Value<DateTime?> lastSyncAt = const i0.Value.absent(),
                i0.Value<String?> historyFrom = const i0.Value.absent(),
                i0.Value<bool> historyComplete = const i0.Value.absent(),
                i0.Value<bool> fullPullPending = const i0.Value.absent(),
                i0.Value<bool> initialPullDone = const i0.Value.absent(),
                i0.Value<int> failedCount = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.SyncStatesCompanion(
                userId: userId,
                cursor: cursor,
                lastSyncAt: lastSyncAt,
                historyFrom: historyFrom,
                historyComplete: historyComplete,
                fullPullPending: fullPullPending,
                initialPullDone: initialPullDone,
                failedCount: failedCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                i0.Value<int> cursor = const i0.Value.absent(),
                i0.Value<DateTime?> lastSyncAt = const i0.Value.absent(),
                i0.Value<String?> historyFrom = const i0.Value.absent(),
                i0.Value<bool> historyComplete = const i0.Value.absent(),
                i0.Value<bool> fullPullPending = const i0.Value.absent(),
                i0.Value<bool> initialPullDone = const i0.Value.absent(),
                i0.Value<int> failedCount = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.SyncStatesCompanion.insert(
                userId: userId,
                cursor: cursor,
                lastSyncAt: lastSyncAt,
                historyFrom: historyFrom,
                historyComplete: historyComplete,
                fullPullPending: fullPullPending,
                initialPullDone: initialPullDone,
                failedCount: failedCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<i1.$SyncStatesTable, i1.SyncStateRow>(table),
                  i0.BaseReferences<
                    i0.GeneratedDatabase,
                    i1.$SyncStatesTable,
                    i1.SyncStateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncStatesTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.$SyncStatesTable,
      i1.SyncStateRow,
      i1.$$SyncStatesTableFilterComposer,
      i1.$$SyncStatesTableOrderingComposer,
      i1.$$SyncStatesTableAnnotationComposer,
      $$SyncStatesTableCreateCompanionBuilder,
      $$SyncStatesTableUpdateCompanionBuilder,
      (
        i1.SyncStateRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.$SyncStatesTable,
          i1.SyncStateRow
        >,
      ),
      i1.SyncStateRow,
      i0.PrefetchHooks Function()
    >;
typedef $$SyncFetchedDaysTableCreateCompanionBuilder =
    i1.SyncFetchedDaysCompanion Function({
      required String userId,
      required String date,
      i0.Value<int> rowid,
    });
typedef $$SyncFetchedDaysTableUpdateCompanionBuilder =
    i1.SyncFetchedDaysCompanion Function({
      i0.Value<String> userId,
      i0.Value<String> date,
      i0.Value<int> rowid,
    });

class $$SyncFetchedDaysTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$SyncFetchedDaysTable> {
  $$SyncFetchedDaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $$SyncFetchedDaysTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$SyncFetchedDaysTable> {
  $$SyncFetchedDaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $$SyncFetchedDaysTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$SyncFetchedDaysTable> {
  $$SyncFetchedDaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  i0.GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);
}

class $$SyncFetchedDaysTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.$SyncFetchedDaysTable,
          i1.SyncFetchedDayRow,
          i1.$$SyncFetchedDaysTableFilterComposer,
          i1.$$SyncFetchedDaysTableOrderingComposer,
          i1.$$SyncFetchedDaysTableAnnotationComposer,
          $$SyncFetchedDaysTableCreateCompanionBuilder,
          $$SyncFetchedDaysTableUpdateCompanionBuilder,
          (
            i1.SyncFetchedDayRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.$SyncFetchedDaysTable,
              i1.SyncFetchedDayRow
            >,
          ),
          i1.SyncFetchedDayRow,
          i0.PrefetchHooks Function()
        > {
  $$SyncFetchedDaysTableTableManager(
    i0.GeneratedDatabase db,
    i1.$SyncFetchedDaysTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$$SyncFetchedDaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$$SyncFetchedDaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => i1
              .$$SyncFetchedDaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> userId = const i0.Value.absent(),
                i0.Value<String> date = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.SyncFetchedDaysCompanion(
                userId: userId,
                date: date,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String date,
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.SyncFetchedDaysCompanion.insert(
                userId: userId,
                date: date,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<i1.$SyncFetchedDaysTable, i1.SyncFetchedDayRow>(
                    table,
                  ),
                  i0.BaseReferences<
                    i0.GeneratedDatabase,
                    i1.$SyncFetchedDaysTable,
                    i1.SyncFetchedDayRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncFetchedDaysTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.$SyncFetchedDaysTable,
      i1.SyncFetchedDayRow,
      i1.$$SyncFetchedDaysTableFilterComposer,
      i1.$$SyncFetchedDaysTableOrderingComposer,
      i1.$$SyncFetchedDaysTableAnnotationComposer,
      $$SyncFetchedDaysTableCreateCompanionBuilder,
      $$SyncFetchedDaysTableUpdateCompanionBuilder,
      (
        i1.SyncFetchedDayRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.$SyncFetchedDaysTable,
          i1.SyncFetchedDayRow
        >,
      ),
      i1.SyncFetchedDayRow,
      i0.PrefetchHooks Function()
    >;

class $SyncStatesTable extends i2.SyncStates
    with i0.TableInfo<$SyncStatesTable, i1.SyncStateRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncStatesTable(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _userIdMeta = const i0.VerificationMeta(
    'userId',
  );
  @override
  late final i0.GeneratedColumn<String> userId = i0.GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _cursorMeta = const i0.VerificationMeta(
    'cursor',
  );
  @override
  late final i0.GeneratedColumn<int> cursor = i0.GeneratedColumn<int>(
    'cursor',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const i3.Constant(0),
  );
  static const i0.VerificationMeta _lastSyncAtMeta = const i0.VerificationMeta(
    'lastSyncAt',
  );
  @override
  late final i0.GeneratedColumn<DateTime> lastSyncAt =
      i0.GeneratedColumn<DateTime>(
        'last_sync_at',
        aliasedName,
        true,
        type: i0.DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const i0.VerificationMeta _historyFromMeta = const i0.VerificationMeta(
    'historyFrom',
  );
  @override
  late final i0.GeneratedColumn<String> historyFrom =
      i0.GeneratedColumn<String>(
        'history_from',
        aliasedName,
        true,
        type: i0.DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const i0.VerificationMeta _historyCompleteMeta =
      const i0.VerificationMeta('historyComplete');
  @override
  late final i0.GeneratedColumn<bool> historyComplete =
      i0.GeneratedColumn<bool>(
        'history_complete',
        aliasedName,
        false,
        type: i0.DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: i0.GeneratedColumn.constraintIsAlways(
          'CHECK ("history_complete" IN (0, 1))',
        ),
        defaultValue: const i3.Constant(false),
      );
  static const i0.VerificationMeta _fullPullPendingMeta =
      const i0.VerificationMeta('fullPullPending');
  @override
  late final i0.GeneratedColumn<bool> fullPullPending =
      i0.GeneratedColumn<bool>(
        'full_pull_pending',
        aliasedName,
        false,
        type: i0.DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: i0.GeneratedColumn.constraintIsAlways(
          'CHECK ("full_pull_pending" IN (0, 1))',
        ),
        defaultValue: const i3.Constant(false),
      );
  static const i0.VerificationMeta _initialPullDoneMeta =
      const i0.VerificationMeta('initialPullDone');
  @override
  late final i0.GeneratedColumn<bool> initialPullDone =
      i0.GeneratedColumn<bool>(
        'initial_pull_done',
        aliasedName,
        false,
        type: i0.DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: i0.GeneratedColumn.constraintIsAlways(
          'CHECK ("initial_pull_done" IN (0, 1))',
        ),
        defaultValue: const i3.Constant(false),
      );
  static const i0.VerificationMeta _failedCountMeta = const i0.VerificationMeta(
    'failedCount',
  );
  @override
  late final i0.GeneratedColumn<int> failedCount = i0.GeneratedColumn<int>(
    'failed_count',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const i3.Constant(0),
  );
  @override
  List<i0.GeneratedColumn> get $columns => [
    userId,
    cursor,
    lastSyncAt,
    historyFrom,
    historyComplete,
    fullPullPending,
    initialPullDone,
    failedCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_state';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.SyncStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('cursor')) {
      context.handle(
        _cursorMeta,
        cursor.isAcceptableOrUnknown(data['cursor']!, _cursorMeta),
      );
    }
    if (data.containsKey('last_sync_at')) {
      context.handle(
        _lastSyncAtMeta,
        lastSyncAt.isAcceptableOrUnknown(
          data['last_sync_at']!,
          _lastSyncAtMeta,
        ),
      );
    }
    if (data.containsKey('history_from')) {
      context.handle(
        _historyFromMeta,
        historyFrom.isAcceptableOrUnknown(
          data['history_from']!,
          _historyFromMeta,
        ),
      );
    }
    if (data.containsKey('history_complete')) {
      context.handle(
        _historyCompleteMeta,
        historyComplete.isAcceptableOrUnknown(
          data['history_complete']!,
          _historyCompleteMeta,
        ),
      );
    }
    if (data.containsKey('full_pull_pending')) {
      context.handle(
        _fullPullPendingMeta,
        fullPullPending.isAcceptableOrUnknown(
          data['full_pull_pending']!,
          _fullPullPendingMeta,
        ),
      );
    }
    if (data.containsKey('initial_pull_done')) {
      context.handle(
        _initialPullDoneMeta,
        initialPullDone.isAcceptableOrUnknown(
          data['initial_pull_done']!,
          _initialPullDoneMeta,
        ),
      );
    }
    if (data.containsKey('failed_count')) {
      context.handle(
        _failedCountMeta,
        failedCount.isAcceptableOrUnknown(
          data['failed_count']!,
          _failedCountMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {userId};
  @override
  i1.SyncStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.SyncStateRow(
      userId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      cursor: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}cursor'],
      )!,
      lastSyncAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.dateTime,
        data['${effectivePrefix}last_sync_at'],
      ),
      historyFrom: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}history_from'],
      ),
      historyComplete: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}history_complete'],
      )!,
      fullPullPending: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}full_pull_pending'],
      )!,
      initialPullDone: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}initial_pull_done'],
      )!,
      failedCount: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}failed_count'],
      )!,
    );
  }

  @override
  $SyncStatesTable createAlias(String alias) {
    return $SyncStatesTable(attachedDatabase, alias);
  }
}

class SyncStateRow extends i0.DataClass
    implements i0.Insertable<i1.SyncStateRow> {
  final String userId;
  final int cursor;
  final DateTime? lastSyncAt;
  final String? historyFrom;
  final bool historyComplete;
  final bool fullPullPending;
  final bool initialPullDone;
  final int failedCount;
  const SyncStateRow({
    required this.userId,
    required this.cursor,
    this.lastSyncAt,
    this.historyFrom,
    required this.historyComplete,
    required this.fullPullPending,
    required this.initialPullDone,
    required this.failedCount,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['user_id'] = i0.Variable<String>(userId);
    map['cursor'] = i0.Variable<int>(cursor);
    if (!nullToAbsent || lastSyncAt != null) {
      map['last_sync_at'] = i0.Variable<DateTime>(lastSyncAt);
    }
    if (!nullToAbsent || historyFrom != null) {
      map['history_from'] = i0.Variable<String>(historyFrom);
    }
    map['history_complete'] = i0.Variable<bool>(historyComplete);
    map['full_pull_pending'] = i0.Variable<bool>(fullPullPending);
    map['initial_pull_done'] = i0.Variable<bool>(initialPullDone);
    map['failed_count'] = i0.Variable<int>(failedCount);
    return map;
  }

  i1.SyncStatesCompanion toCompanion(bool nullToAbsent) {
    return i1.SyncStatesCompanion(
      userId: i0.Value(userId),
      cursor: i0.Value(cursor),
      lastSyncAt: lastSyncAt == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(lastSyncAt),
      historyFrom: historyFrom == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(historyFrom),
      historyComplete: i0.Value(historyComplete),
      fullPullPending: i0.Value(fullPullPending),
      initialPullDone: i0.Value(initialPullDone),
      failedCount: i0.Value(failedCount),
    );
  }

  factory SyncStateRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return SyncStateRow(
      userId: serializer.fromJson<String>(json['userId']),
      cursor: serializer.fromJson<int>(json['cursor']),
      lastSyncAt: serializer.fromJson<DateTime?>(json['lastSyncAt']),
      historyFrom: serializer.fromJson<String?>(json['historyFrom']),
      historyComplete: serializer.fromJson<bool>(json['historyComplete']),
      fullPullPending: serializer.fromJson<bool>(json['fullPullPending']),
      initialPullDone: serializer.fromJson<bool>(json['initialPullDone']),
      failedCount: serializer.fromJson<int>(json['failedCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'cursor': serializer.toJson<int>(cursor),
      'lastSyncAt': serializer.toJson<DateTime?>(lastSyncAt),
      'historyFrom': serializer.toJson<String?>(historyFrom),
      'historyComplete': serializer.toJson<bool>(historyComplete),
      'fullPullPending': serializer.toJson<bool>(fullPullPending),
      'initialPullDone': serializer.toJson<bool>(initialPullDone),
      'failedCount': serializer.toJson<int>(failedCount),
    };
  }

  i1.SyncStateRow copyWith({
    String? userId,
    int? cursor,
    i0.Value<DateTime?> lastSyncAt = const i0.Value.absent(),
    i0.Value<String?> historyFrom = const i0.Value.absent(),
    bool? historyComplete,
    bool? fullPullPending,
    bool? initialPullDone,
    int? failedCount,
  }) => i1.SyncStateRow(
    userId: userId ?? this.userId,
    cursor: cursor ?? this.cursor,
    lastSyncAt: lastSyncAt.present ? lastSyncAt.value : this.lastSyncAt,
    historyFrom: historyFrom.present ? historyFrom.value : this.historyFrom,
    historyComplete: historyComplete ?? this.historyComplete,
    fullPullPending: fullPullPending ?? this.fullPullPending,
    initialPullDone: initialPullDone ?? this.initialPullDone,
    failedCount: failedCount ?? this.failedCount,
  );
  SyncStateRow copyWithCompanion(i1.SyncStatesCompanion data) {
    return SyncStateRow(
      userId: data.userId.present ? data.userId.value : this.userId,
      cursor: data.cursor.present ? data.cursor.value : this.cursor,
      lastSyncAt: data.lastSyncAt.present
          ? data.lastSyncAt.value
          : this.lastSyncAt,
      historyFrom: data.historyFrom.present
          ? data.historyFrom.value
          : this.historyFrom,
      historyComplete: data.historyComplete.present
          ? data.historyComplete.value
          : this.historyComplete,
      fullPullPending: data.fullPullPending.present
          ? data.fullPullPending.value
          : this.fullPullPending,
      initialPullDone: data.initialPullDone.present
          ? data.initialPullDone.value
          : this.initialPullDone,
      failedCount: data.failedCount.present
          ? data.failedCount.value
          : this.failedCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateRow(')
          ..write('userId: $userId, ')
          ..write('cursor: $cursor, ')
          ..write('lastSyncAt: $lastSyncAt, ')
          ..write('historyFrom: $historyFrom, ')
          ..write('historyComplete: $historyComplete, ')
          ..write('fullPullPending: $fullPullPending, ')
          ..write('initialPullDone: $initialPullDone, ')
          ..write('failedCount: $failedCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    cursor,
    lastSyncAt,
    historyFrom,
    historyComplete,
    fullPullPending,
    initialPullDone,
    failedCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.SyncStateRow &&
          other.userId == this.userId &&
          other.cursor == this.cursor &&
          other.lastSyncAt == this.lastSyncAt &&
          other.historyFrom == this.historyFrom &&
          other.historyComplete == this.historyComplete &&
          other.fullPullPending == this.fullPullPending &&
          other.initialPullDone == this.initialPullDone &&
          other.failedCount == this.failedCount);
}

class SyncStatesCompanion extends i0.UpdateCompanion<i1.SyncStateRow> {
  final i0.Value<String> userId;
  final i0.Value<int> cursor;
  final i0.Value<DateTime?> lastSyncAt;
  final i0.Value<String?> historyFrom;
  final i0.Value<bool> historyComplete;
  final i0.Value<bool> fullPullPending;
  final i0.Value<bool> initialPullDone;
  final i0.Value<int> failedCount;
  final i0.Value<int> rowid;
  const SyncStatesCompanion({
    this.userId = const i0.Value.absent(),
    this.cursor = const i0.Value.absent(),
    this.lastSyncAt = const i0.Value.absent(),
    this.historyFrom = const i0.Value.absent(),
    this.historyComplete = const i0.Value.absent(),
    this.fullPullPending = const i0.Value.absent(),
    this.initialPullDone = const i0.Value.absent(),
    this.failedCount = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  SyncStatesCompanion.insert({
    required String userId,
    this.cursor = const i0.Value.absent(),
    this.lastSyncAt = const i0.Value.absent(),
    this.historyFrom = const i0.Value.absent(),
    this.historyComplete = const i0.Value.absent(),
    this.fullPullPending = const i0.Value.absent(),
    this.initialPullDone = const i0.Value.absent(),
    this.failedCount = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : userId = i0.Value(userId);
  static i0.Insertable<i1.SyncStateRow> custom({
    i0.Expression<String>? userId,
    i0.Expression<int>? cursor,
    i0.Expression<DateTime>? lastSyncAt,
    i0.Expression<String>? historyFrom,
    i0.Expression<bool>? historyComplete,
    i0.Expression<bool>? fullPullPending,
    i0.Expression<bool>? initialPullDone,
    i0.Expression<int>? failedCount,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (cursor != null) 'cursor': cursor,
      if (lastSyncAt != null) 'last_sync_at': lastSyncAt,
      if (historyFrom != null) 'history_from': historyFrom,
      if (historyComplete != null) 'history_complete': historyComplete,
      if (fullPullPending != null) 'full_pull_pending': fullPullPending,
      if (initialPullDone != null) 'initial_pull_done': initialPullDone,
      if (failedCount != null) 'failed_count': failedCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.SyncStatesCompanion copyWith({
    i0.Value<String>? userId,
    i0.Value<int>? cursor,
    i0.Value<DateTime?>? lastSyncAt,
    i0.Value<String?>? historyFrom,
    i0.Value<bool>? historyComplete,
    i0.Value<bool>? fullPullPending,
    i0.Value<bool>? initialPullDone,
    i0.Value<int>? failedCount,
    i0.Value<int>? rowid,
  }) {
    return i1.SyncStatesCompanion(
      userId: userId ?? this.userId,
      cursor: cursor ?? this.cursor,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      historyFrom: historyFrom ?? this.historyFrom,
      historyComplete: historyComplete ?? this.historyComplete,
      fullPullPending: fullPullPending ?? this.fullPullPending,
      initialPullDone: initialPullDone ?? this.initialPullDone,
      failedCount: failedCount ?? this.failedCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (userId.present) {
      map['user_id'] = i0.Variable<String>(userId.value);
    }
    if (cursor.present) {
      map['cursor'] = i0.Variable<int>(cursor.value);
    }
    if (lastSyncAt.present) {
      map['last_sync_at'] = i0.Variable<DateTime>(lastSyncAt.value);
    }
    if (historyFrom.present) {
      map['history_from'] = i0.Variable<String>(historyFrom.value);
    }
    if (historyComplete.present) {
      map['history_complete'] = i0.Variable<bool>(historyComplete.value);
    }
    if (fullPullPending.present) {
      map['full_pull_pending'] = i0.Variable<bool>(fullPullPending.value);
    }
    if (initialPullDone.present) {
      map['initial_pull_done'] = i0.Variable<bool>(initialPullDone.value);
    }
    if (failedCount.present) {
      map['failed_count'] = i0.Variable<int>(failedCount.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStatesCompanion(')
          ..write('userId: $userId, ')
          ..write('cursor: $cursor, ')
          ..write('lastSyncAt: $lastSyncAt, ')
          ..write('historyFrom: $historyFrom, ')
          ..write('historyComplete: $historyComplete, ')
          ..write('fullPullPending: $fullPullPending, ')
          ..write('initialPullDone: $initialPullDone, ')
          ..write('failedCount: $failedCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncFetchedDaysTable extends i2.SyncFetchedDays
    with i0.TableInfo<$SyncFetchedDaysTable, i1.SyncFetchedDayRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncFetchedDaysTable(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _userIdMeta = const i0.VerificationMeta(
    'userId',
  );
  @override
  late final i0.GeneratedColumn<String> userId = i0.GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _dateMeta = const i0.VerificationMeta(
    'date',
  );
  @override
  late final i0.GeneratedColumn<String> date = i0.GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<i0.GeneratedColumn> get $columns => [userId, date];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_fetched_days';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.SyncFetchedDayRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {userId, date};
  @override
  i1.SyncFetchedDayRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.SyncFetchedDayRow(
      userId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      date: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
    );
  }

  @override
  $SyncFetchedDaysTable createAlias(String alias) {
    return $SyncFetchedDaysTable(attachedDatabase, alias);
  }
}

class SyncFetchedDayRow extends i0.DataClass
    implements i0.Insertable<i1.SyncFetchedDayRow> {
  final String userId;
  final String date;
  const SyncFetchedDayRow({required this.userId, required this.date});
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['user_id'] = i0.Variable<String>(userId);
    map['date'] = i0.Variable<String>(date);
    return map;
  }

  i1.SyncFetchedDaysCompanion toCompanion(bool nullToAbsent) {
    return i1.SyncFetchedDaysCompanion(
      userId: i0.Value(userId),
      date: i0.Value(date),
    );
  }

  factory SyncFetchedDayRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return SyncFetchedDayRow(
      userId: serializer.fromJson<String>(json['userId']),
      date: serializer.fromJson<String>(json['date']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'date': serializer.toJson<String>(date),
    };
  }

  i1.SyncFetchedDayRow copyWith({String? userId, String? date}) =>
      i1.SyncFetchedDayRow(
        userId: userId ?? this.userId,
        date: date ?? this.date,
      );
  SyncFetchedDayRow copyWithCompanion(i1.SyncFetchedDaysCompanion data) {
    return SyncFetchedDayRow(
      userId: data.userId.present ? data.userId.value : this.userId,
      date: data.date.present ? data.date.value : this.date,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncFetchedDayRow(')
          ..write('userId: $userId, ')
          ..write('date: $date')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, date);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.SyncFetchedDayRow &&
          other.userId == this.userId &&
          other.date == this.date);
}

class SyncFetchedDaysCompanion
    extends i0.UpdateCompanion<i1.SyncFetchedDayRow> {
  final i0.Value<String> userId;
  final i0.Value<String> date;
  final i0.Value<int> rowid;
  const SyncFetchedDaysCompanion({
    this.userId = const i0.Value.absent(),
    this.date = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  SyncFetchedDaysCompanion.insert({
    required String userId,
    required String date,
    this.rowid = const i0.Value.absent(),
  }) : userId = i0.Value(userId),
       date = i0.Value(date);
  static i0.Insertable<i1.SyncFetchedDayRow> custom({
    i0.Expression<String>? userId,
    i0.Expression<String>? date,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (date != null) 'date': date,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.SyncFetchedDaysCompanion copyWith({
    i0.Value<String>? userId,
    i0.Value<String>? date,
    i0.Value<int>? rowid,
  }) {
    return i1.SyncFetchedDaysCompanion(
      userId: userId ?? this.userId,
      date: date ?? this.date,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (userId.present) {
      map['user_id'] = i0.Variable<String>(userId.value);
    }
    if (date.present) {
      map['date'] = i0.Variable<String>(date.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncFetchedDaysCompanion(')
          ..write('userId: $userId, ')
          ..write('date: $date, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}
