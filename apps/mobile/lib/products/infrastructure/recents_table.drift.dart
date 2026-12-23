// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/products/infrastructure/recents_table.drift.dart'
    as i1;
import 'package:lean_tracker/products/infrastructure/recents_table.dart' as i2;
import 'package:drift/src/runtime/query_builder/query_builder.dart' as i3;

typedef $$RecentProductsTableCreateCompanionBuilder =
    i1.RecentProductsCompanion Function({
      required String userId,
      required String productKey,
      required String productSnapshot,
      required double lastQuantity,
      required String lastUnit,
      required DateTime lastUsedAt,
      i0.Value<bool> pending,
      i0.Value<int> rowid,
    });
typedef $$RecentProductsTableUpdateCompanionBuilder =
    i1.RecentProductsCompanion Function({
      i0.Value<String> userId,
      i0.Value<String> productKey,
      i0.Value<String> productSnapshot,
      i0.Value<double> lastQuantity,
      i0.Value<String> lastUnit,
      i0.Value<DateTime> lastUsedAt,
      i0.Value<bool> pending,
      i0.Value<int> rowid,
    });

class $$RecentProductsTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$RecentProductsTable> {
  $$RecentProductsTableFilterComposer({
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

  i0.ColumnFilters<String> get productKey => $composableBuilder(
    column: $table.productKey,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get productSnapshot => $composableBuilder(
    column: $table.productSnapshot,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<double> get lastQuantity => $composableBuilder(
    column: $table.lastQuantity,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get lastUnit => $composableBuilder(
    column: $table.lastUnit,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<DateTime> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $$RecentProductsTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$RecentProductsTable> {
  $$RecentProductsTableOrderingComposer({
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

  i0.ColumnOrderings<String> get productKey => $composableBuilder(
    column: $table.productKey,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get productSnapshot => $composableBuilder(
    column: $table.productSnapshot,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<double> get lastQuantity => $composableBuilder(
    column: $table.lastQuantity,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get lastUnit => $composableBuilder(
    column: $table.lastUnit,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<DateTime> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $$RecentProductsTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$RecentProductsTable> {
  $$RecentProductsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  i0.GeneratedColumn<String> get productKey => $composableBuilder(
    column: $table.productKey,
    builder: (column) => column,
  );

  i0.GeneratedColumn<String> get productSnapshot => $composableBuilder(
    column: $table.productSnapshot,
    builder: (column) => column,
  );

  i0.GeneratedColumn<double> get lastQuantity => $composableBuilder(
    column: $table.lastQuantity,
    builder: (column) => column,
  );

  i0.GeneratedColumn<String> get lastUnit =>
      $composableBuilder(column: $table.lastUnit, builder: (column) => column);

  i0.GeneratedColumn<DateTime> get lastUsedAt => $composableBuilder(
    column: $table.lastUsedAt,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get pending =>
      $composableBuilder(column: $table.pending, builder: (column) => column);
}

class $$RecentProductsTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.$RecentProductsTable,
          i1.RecentRow,
          i1.$$RecentProductsTableFilterComposer,
          i1.$$RecentProductsTableOrderingComposer,
          i1.$$RecentProductsTableAnnotationComposer,
          $$RecentProductsTableCreateCompanionBuilder,
          $$RecentProductsTableUpdateCompanionBuilder,
          (
            i1.RecentRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.$RecentProductsTable,
              i1.RecentRow
            >,
          ),
          i1.RecentRow,
          i0.PrefetchHooks Function()
        > {
  $$RecentProductsTableTableManager(
    i0.GeneratedDatabase db,
    i1.$RecentProductsTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$$RecentProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$$RecentProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => i1
              .$$RecentProductsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> userId = const i0.Value.absent(),
                i0.Value<String> productKey = const i0.Value.absent(),
                i0.Value<String> productSnapshot = const i0.Value.absent(),
                i0.Value<double> lastQuantity = const i0.Value.absent(),
                i0.Value<String> lastUnit = const i0.Value.absent(),
                i0.Value<DateTime> lastUsedAt = const i0.Value.absent(),
                i0.Value<bool> pending = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.RecentProductsCompanion(
                userId: userId,
                productKey: productKey,
                productSnapshot: productSnapshot,
                lastQuantity: lastQuantity,
                lastUnit: lastUnit,
                lastUsedAt: lastUsedAt,
                pending: pending,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String productKey,
                required String productSnapshot,
                required double lastQuantity,
                required String lastUnit,
                required DateTime lastUsedAt,
                i0.Value<bool> pending = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.RecentProductsCompanion.insert(
                userId: userId,
                productKey: productKey,
                productSnapshot: productSnapshot,
                lastQuantity: lastQuantity,
                lastUnit: lastUnit,
                lastUsedAt: lastUsedAt,
                pending: pending,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<i1.$RecentProductsTable, i1.RecentRow>(table),
                  i0.BaseReferences<
                    i0.GeneratedDatabase,
                    i1.$RecentProductsTable,
                    i1.RecentRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecentProductsTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.$RecentProductsTable,
      i1.RecentRow,
      i1.$$RecentProductsTableFilterComposer,
      i1.$$RecentProductsTableOrderingComposer,
      i1.$$RecentProductsTableAnnotationComposer,
      $$RecentProductsTableCreateCompanionBuilder,
      $$RecentProductsTableUpdateCompanionBuilder,
      (
        i1.RecentRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.$RecentProductsTable,
          i1.RecentRow
        >,
      ),
      i1.RecentRow,
      i0.PrefetchHooks Function()
    >;

class $RecentProductsTable extends i2.RecentProducts
    with i0.TableInfo<$RecentProductsTable, i1.RecentRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecentProductsTable(this.attachedDatabase, [this._alias]);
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
  static const i0.VerificationMeta _productKeyMeta = const i0.VerificationMeta(
    'productKey',
  );
  @override
  late final i0.GeneratedColumn<String> productKey = i0.GeneratedColumn<String>(
    'product_key',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _productSnapshotMeta =
      const i0.VerificationMeta('productSnapshot');
  @override
  late final i0.GeneratedColumn<String> productSnapshot =
      i0.GeneratedColumn<String>(
        'product_snapshot',
        aliasedName,
        false,
        type: i0.DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const i0.VerificationMeta _lastQuantityMeta =
      const i0.VerificationMeta('lastQuantity');
  @override
  late final i0.GeneratedColumn<double> lastQuantity =
      i0.GeneratedColumn<double>(
        'last_quantity',
        aliasedName,
        false,
        type: i0.DriftSqlType.double,
        requiredDuringInsert: true,
      );
  static const i0.VerificationMeta _lastUnitMeta = const i0.VerificationMeta(
    'lastUnit',
  );
  @override
  late final i0.GeneratedColumn<String> lastUnit = i0.GeneratedColumn<String>(
    'last_unit',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _lastUsedAtMeta = const i0.VerificationMeta(
    'lastUsedAt',
  );
  @override
  late final i0.GeneratedColumn<DateTime> lastUsedAt =
      i0.GeneratedColumn<DateTime>(
        'last_used_at',
        aliasedName,
        false,
        type: i0.DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const i0.VerificationMeta _pendingMeta = const i0.VerificationMeta(
    'pending',
  );
  @override
  late final i0.GeneratedColumn<bool> pending = i0.GeneratedColumn<bool>(
    'pending',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: i0.GeneratedColumn.constraintIsAlways(
      'CHECK ("pending" IN (0, 1))',
    ),
    defaultValue: const i3.Constant(true),
  );
  @override
  List<i0.GeneratedColumn> get $columns => [
    userId,
    productKey,
    productSnapshot,
    lastQuantity,
    lastUnit,
    lastUsedAt,
    pending,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recents';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.RecentRow> instance, {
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
    if (data.containsKey('product_key')) {
      context.handle(
        _productKeyMeta,
        productKey.isAcceptableOrUnknown(data['product_key']!, _productKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_productKeyMeta);
    }
    if (data.containsKey('product_snapshot')) {
      context.handle(
        _productSnapshotMeta,
        productSnapshot.isAcceptableOrUnknown(
          data['product_snapshot']!,
          _productSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_productSnapshotMeta);
    }
    if (data.containsKey('last_quantity')) {
      context.handle(
        _lastQuantityMeta,
        lastQuantity.isAcceptableOrUnknown(
          data['last_quantity']!,
          _lastQuantityMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastQuantityMeta);
    }
    if (data.containsKey('last_unit')) {
      context.handle(
        _lastUnitMeta,
        lastUnit.isAcceptableOrUnknown(data['last_unit']!, _lastUnitMeta),
      );
    } else if (isInserting) {
      context.missing(_lastUnitMeta);
    }
    if (data.containsKey('last_used_at')) {
      context.handle(
        _lastUsedAtMeta,
        lastUsedAt.isAcceptableOrUnknown(
          data['last_used_at']!,
          _lastUsedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastUsedAtMeta);
    }
    if (data.containsKey('pending')) {
      context.handle(
        _pendingMeta,
        pending.isAcceptableOrUnknown(data['pending']!, _pendingMeta),
      );
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {userId, productKey};
  @override
  i1.RecentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.RecentRow(
      userId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      productKey: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}product_key'],
      )!,
      productSnapshot: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}product_snapshot'],
      )!,
      lastQuantity: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.double,
        data['${effectivePrefix}last_quantity'],
      )!,
      lastUnit: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}last_unit'],
      )!,
      lastUsedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.dateTime,
        data['${effectivePrefix}last_used_at'],
      )!,
      pending: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}pending'],
      )!,
    );
  }

  @override
  $RecentProductsTable createAlias(String alias) {
    return $RecentProductsTable(attachedDatabase, alias);
  }
}

class RecentRow extends i0.DataClass implements i0.Insertable<i1.RecentRow> {
  final String userId;
  final String productKey;
  final String productSnapshot;
  final double lastQuantity;
  final String lastUnit;
  final DateTime lastUsedAt;

  /// True from the user's change until the server has taken it (FR-013); sync sends these rows.
  final bool pending;
  const RecentRow({
    required this.userId,
    required this.productKey,
    required this.productSnapshot,
    required this.lastQuantity,
    required this.lastUnit,
    required this.lastUsedAt,
    required this.pending,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['user_id'] = i0.Variable<String>(userId);
    map['product_key'] = i0.Variable<String>(productKey);
    map['product_snapshot'] = i0.Variable<String>(productSnapshot);
    map['last_quantity'] = i0.Variable<double>(lastQuantity);
    map['last_unit'] = i0.Variable<String>(lastUnit);
    map['last_used_at'] = i0.Variable<DateTime>(lastUsedAt);
    map['pending'] = i0.Variable<bool>(pending);
    return map;
  }

  i1.RecentProductsCompanion toCompanion(bool nullToAbsent) {
    return i1.RecentProductsCompanion(
      userId: i0.Value(userId),
      productKey: i0.Value(productKey),
      productSnapshot: i0.Value(productSnapshot),
      lastQuantity: i0.Value(lastQuantity),
      lastUnit: i0.Value(lastUnit),
      lastUsedAt: i0.Value(lastUsedAt),
      pending: i0.Value(pending),
    );
  }

  factory RecentRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return RecentRow(
      userId: serializer.fromJson<String>(json['userId']),
      productKey: serializer.fromJson<String>(json['productKey']),
      productSnapshot: serializer.fromJson<String>(json['productSnapshot']),
      lastQuantity: serializer.fromJson<double>(json['lastQuantity']),
      lastUnit: serializer.fromJson<String>(json['lastUnit']),
      lastUsedAt: serializer.fromJson<DateTime>(json['lastUsedAt']),
      pending: serializer.fromJson<bool>(json['pending']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'productKey': serializer.toJson<String>(productKey),
      'productSnapshot': serializer.toJson<String>(productSnapshot),
      'lastQuantity': serializer.toJson<double>(lastQuantity),
      'lastUnit': serializer.toJson<String>(lastUnit),
      'lastUsedAt': serializer.toJson<DateTime>(lastUsedAt),
      'pending': serializer.toJson<bool>(pending),
    };
  }

  i1.RecentRow copyWith({
    String? userId,
    String? productKey,
    String? productSnapshot,
    double? lastQuantity,
    String? lastUnit,
    DateTime? lastUsedAt,
    bool? pending,
  }) => i1.RecentRow(
    userId: userId ?? this.userId,
    productKey: productKey ?? this.productKey,
    productSnapshot: productSnapshot ?? this.productSnapshot,
    lastQuantity: lastQuantity ?? this.lastQuantity,
    lastUnit: lastUnit ?? this.lastUnit,
    lastUsedAt: lastUsedAt ?? this.lastUsedAt,
    pending: pending ?? this.pending,
  );
  RecentRow copyWithCompanion(i1.RecentProductsCompanion data) {
    return RecentRow(
      userId: data.userId.present ? data.userId.value : this.userId,
      productKey: data.productKey.present
          ? data.productKey.value
          : this.productKey,
      productSnapshot: data.productSnapshot.present
          ? data.productSnapshot.value
          : this.productSnapshot,
      lastQuantity: data.lastQuantity.present
          ? data.lastQuantity.value
          : this.lastQuantity,
      lastUnit: data.lastUnit.present ? data.lastUnit.value : this.lastUnit,
      lastUsedAt: data.lastUsedAt.present
          ? data.lastUsedAt.value
          : this.lastUsedAt,
      pending: data.pending.present ? data.pending.value : this.pending,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecentRow(')
          ..write('userId: $userId, ')
          ..write('productKey: $productKey, ')
          ..write('productSnapshot: $productSnapshot, ')
          ..write('lastQuantity: $lastQuantity, ')
          ..write('lastUnit: $lastUnit, ')
          ..write('lastUsedAt: $lastUsedAt, ')
          ..write('pending: $pending')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    productKey,
    productSnapshot,
    lastQuantity,
    lastUnit,
    lastUsedAt,
    pending,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.RecentRow &&
          other.userId == this.userId &&
          other.productKey == this.productKey &&
          other.productSnapshot == this.productSnapshot &&
          other.lastQuantity == this.lastQuantity &&
          other.lastUnit == this.lastUnit &&
          other.lastUsedAt == this.lastUsedAt &&
          other.pending == this.pending);
}

class RecentProductsCompanion extends i0.UpdateCompanion<i1.RecentRow> {
  final i0.Value<String> userId;
  final i0.Value<String> productKey;
  final i0.Value<String> productSnapshot;
  final i0.Value<double> lastQuantity;
  final i0.Value<String> lastUnit;
  final i0.Value<DateTime> lastUsedAt;
  final i0.Value<bool> pending;
  final i0.Value<int> rowid;
  const RecentProductsCompanion({
    this.userId = const i0.Value.absent(),
    this.productKey = const i0.Value.absent(),
    this.productSnapshot = const i0.Value.absent(),
    this.lastQuantity = const i0.Value.absent(),
    this.lastUnit = const i0.Value.absent(),
    this.lastUsedAt = const i0.Value.absent(),
    this.pending = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  RecentProductsCompanion.insert({
    required String userId,
    required String productKey,
    required String productSnapshot,
    required double lastQuantity,
    required String lastUnit,
    required DateTime lastUsedAt,
    this.pending = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : userId = i0.Value(userId),
       productKey = i0.Value(productKey),
       productSnapshot = i0.Value(productSnapshot),
       lastQuantity = i0.Value(lastQuantity),
       lastUnit = i0.Value(lastUnit),
       lastUsedAt = i0.Value(lastUsedAt);
  static i0.Insertable<i1.RecentRow> custom({
    i0.Expression<String>? userId,
    i0.Expression<String>? productKey,
    i0.Expression<String>? productSnapshot,
    i0.Expression<double>? lastQuantity,
    i0.Expression<String>? lastUnit,
    i0.Expression<DateTime>? lastUsedAt,
    i0.Expression<bool>? pending,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (productKey != null) 'product_key': productKey,
      if (productSnapshot != null) 'product_snapshot': productSnapshot,
      if (lastQuantity != null) 'last_quantity': lastQuantity,
      if (lastUnit != null) 'last_unit': lastUnit,
      if (lastUsedAt != null) 'last_used_at': lastUsedAt,
      if (pending != null) 'pending': pending,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.RecentProductsCompanion copyWith({
    i0.Value<String>? userId,
    i0.Value<String>? productKey,
    i0.Value<String>? productSnapshot,
    i0.Value<double>? lastQuantity,
    i0.Value<String>? lastUnit,
    i0.Value<DateTime>? lastUsedAt,
    i0.Value<bool>? pending,
    i0.Value<int>? rowid,
  }) {
    return i1.RecentProductsCompanion(
      userId: userId ?? this.userId,
      productKey: productKey ?? this.productKey,
      productSnapshot: productSnapshot ?? this.productSnapshot,
      lastQuantity: lastQuantity ?? this.lastQuantity,
      lastUnit: lastUnit ?? this.lastUnit,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      pending: pending ?? this.pending,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (userId.present) {
      map['user_id'] = i0.Variable<String>(userId.value);
    }
    if (productKey.present) {
      map['product_key'] = i0.Variable<String>(productKey.value);
    }
    if (productSnapshot.present) {
      map['product_snapshot'] = i0.Variable<String>(productSnapshot.value);
    }
    if (lastQuantity.present) {
      map['last_quantity'] = i0.Variable<double>(lastQuantity.value);
    }
    if (lastUnit.present) {
      map['last_unit'] = i0.Variable<String>(lastUnit.value);
    }
    if (lastUsedAt.present) {
      map['last_used_at'] = i0.Variable<DateTime>(lastUsedAt.value);
    }
    if (pending.present) {
      map['pending'] = i0.Variable<bool>(pending.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecentProductsCompanion(')
          ..write('userId: $userId, ')
          ..write('productKey: $productKey, ')
          ..write('productSnapshot: $productSnapshot, ')
          ..write('lastQuantity: $lastQuantity, ')
          ..write('lastUnit: $lastUnit, ')
          ..write('lastUsedAt: $lastUsedAt, ')
          ..write('pending: $pending, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}
