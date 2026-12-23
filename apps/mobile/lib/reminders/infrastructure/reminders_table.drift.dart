// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/reminders/infrastructure/reminders_table.drift.dart'
    as i1;
import 'package:lean_tracker/reminders/infrastructure/reminders_table.dart'
    as i2;

typedef $$RemindersTableCreateCompanionBuilder =
    i1.RemindersCompanion Function({
      required String userId,
      required int minutesOfDay,
      i0.Value<int> rowid,
    });
typedef $$RemindersTableUpdateCompanionBuilder =
    i1.RemindersCompanion Function({
      i0.Value<String> userId,
      i0.Value<int> minutesOfDay,
      i0.Value<int> rowid,
    });

class $$RemindersTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$RemindersTable> {
  $$RemindersTableFilterComposer({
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

  i0.ColumnFilters<int> get minutesOfDay => $composableBuilder(
    column: $table.minutesOfDay,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $$RemindersTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$RemindersTable> {
  $$RemindersTableOrderingComposer({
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

  i0.ColumnOrderings<int> get minutesOfDay => $composableBuilder(
    column: $table.minutesOfDay,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $$RemindersTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$RemindersTable> {
  $$RemindersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  i0.GeneratedColumn<int> get minutesOfDay => $composableBuilder(
    column: $table.minutesOfDay,
    builder: (column) => column,
  );
}

class $$RemindersTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.$RemindersTable,
          i1.ReminderRow,
          i1.$$RemindersTableFilterComposer,
          i1.$$RemindersTableOrderingComposer,
          i1.$$RemindersTableAnnotationComposer,
          $$RemindersTableCreateCompanionBuilder,
          $$RemindersTableUpdateCompanionBuilder,
          (
            i1.ReminderRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.$RemindersTable,
              i1.ReminderRow
            >,
          ),
          i1.ReminderRow,
          i0.PrefetchHooks Function()
        > {
  $$RemindersTableTableManager(
    i0.GeneratedDatabase db,
    i1.$RemindersTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$$RemindersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$$RemindersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$$RemindersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> userId = const i0.Value.absent(),
                i0.Value<int> minutesOfDay = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.RemindersCompanion(
                userId: userId,
                minutesOfDay: minutesOfDay,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required int minutesOfDay,
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.RemindersCompanion.insert(
                userId: userId,
                minutesOfDay: minutesOfDay,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<i1.$RemindersTable, i1.ReminderRow>(table),
                  i0.BaseReferences<
                    i0.GeneratedDatabase,
                    i1.$RemindersTable,
                    i1.ReminderRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RemindersTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.$RemindersTable,
      i1.ReminderRow,
      i1.$$RemindersTableFilterComposer,
      i1.$$RemindersTableOrderingComposer,
      i1.$$RemindersTableAnnotationComposer,
      $$RemindersTableCreateCompanionBuilder,
      $$RemindersTableUpdateCompanionBuilder,
      (
        i1.ReminderRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.$RemindersTable,
          i1.ReminderRow
        >,
      ),
      i1.ReminderRow,
      i0.PrefetchHooks Function()
    >;

class $RemindersTable extends i2.Reminders
    with i0.TableInfo<$RemindersTable, i1.ReminderRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemindersTable(this.attachedDatabase, [this._alias]);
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
  static const i0.VerificationMeta _minutesOfDayMeta =
      const i0.VerificationMeta('minutesOfDay');
  @override
  late final i0.GeneratedColumn<int> minutesOfDay = i0.GeneratedColumn<int>(
    'minutes_of_day',
    aliasedName,
    false,
    type: i0.DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<i0.GeneratedColumn> get $columns => [userId, minutesOfDay];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminders';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.ReminderRow> instance, {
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
    if (data.containsKey('minutes_of_day')) {
      context.handle(
        _minutesOfDayMeta,
        minutesOfDay.isAcceptableOrUnknown(
          data['minutes_of_day']!,
          _minutesOfDayMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_minutesOfDayMeta);
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {userId, minutesOfDay};
  @override
  i1.ReminderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.ReminderRow(
      userId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      minutesOfDay: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.int,
        data['${effectivePrefix}minutes_of_day'],
      )!,
    );
  }

  @override
  $RemindersTable createAlias(String alias) {
    return $RemindersTable(attachedDatabase, alias);
  }
}

class ReminderRow extends i0.DataClass
    implements i0.Insertable<i1.ReminderRow> {
  final String userId;

  /// Minutes since local midnight, 0-1439.
  final int minutesOfDay;
  const ReminderRow({required this.userId, required this.minutesOfDay});
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['user_id'] = i0.Variable<String>(userId);
    map['minutes_of_day'] = i0.Variable<int>(minutesOfDay);
    return map;
  }

  i1.RemindersCompanion toCompanion(bool nullToAbsent) {
    return i1.RemindersCompanion(
      userId: i0.Value(userId),
      minutesOfDay: i0.Value(minutesOfDay),
    );
  }

  factory ReminderRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return ReminderRow(
      userId: serializer.fromJson<String>(json['userId']),
      minutesOfDay: serializer.fromJson<int>(json['minutesOfDay']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'minutesOfDay': serializer.toJson<int>(minutesOfDay),
    };
  }

  i1.ReminderRow copyWith({String? userId, int? minutesOfDay}) =>
      i1.ReminderRow(
        userId: userId ?? this.userId,
        minutesOfDay: minutesOfDay ?? this.minutesOfDay,
      );
  ReminderRow copyWithCompanion(i1.RemindersCompanion data) {
    return ReminderRow(
      userId: data.userId.present ? data.userId.value : this.userId,
      minutesOfDay: data.minutesOfDay.present
          ? data.minutesOfDay.value
          : this.minutesOfDay,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReminderRow(')
          ..write('userId: $userId, ')
          ..write('minutesOfDay: $minutesOfDay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, minutesOfDay);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.ReminderRow &&
          other.userId == this.userId &&
          other.minutesOfDay == this.minutesOfDay);
}

class RemindersCompanion extends i0.UpdateCompanion<i1.ReminderRow> {
  final i0.Value<String> userId;
  final i0.Value<int> minutesOfDay;
  final i0.Value<int> rowid;
  const RemindersCompanion({
    this.userId = const i0.Value.absent(),
    this.minutesOfDay = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  RemindersCompanion.insert({
    required String userId,
    required int minutesOfDay,
    this.rowid = const i0.Value.absent(),
  }) : userId = i0.Value(userId),
       minutesOfDay = i0.Value(minutesOfDay);
  static i0.Insertable<i1.ReminderRow> custom({
    i0.Expression<String>? userId,
    i0.Expression<int>? minutesOfDay,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (minutesOfDay != null) 'minutes_of_day': minutesOfDay,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.RemindersCompanion copyWith({
    i0.Value<String>? userId,
    i0.Value<int>? minutesOfDay,
    i0.Value<int>? rowid,
  }) {
    return i1.RemindersCompanion(
      userId: userId ?? this.userId,
      minutesOfDay: minutesOfDay ?? this.minutesOfDay,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (userId.present) {
      map['user_id'] = i0.Variable<String>(userId.value);
    }
    if (minutesOfDay.present) {
      map['minutes_of_day'] = i0.Variable<int>(minutesOfDay.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemindersCompanion(')
          ..write('userId: $userId, ')
          ..write('minutesOfDay: $minutesOfDay, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}
