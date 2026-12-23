// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart'
    as i1;
import 'package:lean_tracker/products/infrastructure/favorites_table.dart'
    as i2;
import 'package:drift/src/runtime/query_builder/query_builder.dart' as i3;

typedef $$FavoriteProductsTableCreateCompanionBuilder =
    i1.FavoriteProductsCompanion Function({
      required String id,
      required String userId,
      required String productKey,
      required String productSnapshot,
      required DateTime updatedAt,
      i0.Value<DateTime?> deletedAt,
      i0.Value<bool> pending,
      i0.Value<int> rowid,
    });
typedef $$FavoriteProductsTableUpdateCompanionBuilder =
    i1.FavoriteProductsCompanion Function({
      i0.Value<String> id,
      i0.Value<String> userId,
      i0.Value<String> productKey,
      i0.Value<String> productSnapshot,
      i0.Value<DateTime> updatedAt,
      i0.Value<DateTime?> deletedAt,
      i0.Value<bool> pending,
      i0.Value<int> rowid,
    });

class $$FavoriteProductsTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$FavoriteProductsTable> {
  $$FavoriteProductsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnFilters(column),
  );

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

  i0.ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $$FavoriteProductsTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$FavoriteProductsTable> {
  $$FavoriteProductsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => i0.ColumnOrderings(column),
  );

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

  i0.ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get pending => $composableBuilder(
    column: $table.pending,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $$FavoriteProductsTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$FavoriteProductsTable> {
  $$FavoriteProductsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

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

  i0.GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  i0.GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  i0.GeneratedColumn<bool> get pending =>
      $composableBuilder(column: $table.pending, builder: (column) => column);
}

class $$FavoriteProductsTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.$FavoriteProductsTable,
          i1.FavoriteRow,
          i1.$$FavoriteProductsTableFilterComposer,
          i1.$$FavoriteProductsTableOrderingComposer,
          i1.$$FavoriteProductsTableAnnotationComposer,
          $$FavoriteProductsTableCreateCompanionBuilder,
          $$FavoriteProductsTableUpdateCompanionBuilder,
          (
            i1.FavoriteRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.$FavoriteProductsTable,
              i1.FavoriteRow
            >,
          ),
          i1.FavoriteRow,
          i0.PrefetchHooks Function()
        > {
  $$FavoriteProductsTableTableManager(
    i0.GeneratedDatabase db,
    i1.$FavoriteProductsTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$$FavoriteProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => i1
              .$$FavoriteProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$$FavoriteProductsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                i0.Value<String> id = const i0.Value.absent(),
                i0.Value<String> userId = const i0.Value.absent(),
                i0.Value<String> productKey = const i0.Value.absent(),
                i0.Value<String> productSnapshot = const i0.Value.absent(),
                i0.Value<DateTime> updatedAt = const i0.Value.absent(),
                i0.Value<DateTime?> deletedAt = const i0.Value.absent(),
                i0.Value<bool> pending = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.FavoriteProductsCompanion(
                id: id,
                userId: userId,
                productKey: productKey,
                productSnapshot: productSnapshot,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                pending: pending,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String productKey,
                required String productSnapshot,
                required DateTime updatedAt,
                i0.Value<DateTime?> deletedAt = const i0.Value.absent(),
                i0.Value<bool> pending = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.FavoriteProductsCompanion.insert(
                id: id,
                userId: userId,
                productKey: productKey,
                productSnapshot: productSnapshot,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                pending: pending,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<i1.$FavoriteProductsTable, i1.FavoriteRow>(table),
                  i0.BaseReferences<
                    i0.GeneratedDatabase,
                    i1.$FavoriteProductsTable,
                    i1.FavoriteRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FavoriteProductsTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.$FavoriteProductsTable,
      i1.FavoriteRow,
      i1.$$FavoriteProductsTableFilterComposer,
      i1.$$FavoriteProductsTableOrderingComposer,
      i1.$$FavoriteProductsTableAnnotationComposer,
      $$FavoriteProductsTableCreateCompanionBuilder,
      $$FavoriteProductsTableUpdateCompanionBuilder,
      (
        i1.FavoriteRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.$FavoriteProductsTable,
          i1.FavoriteRow
        >,
      ),
      i1.FavoriteRow,
      i0.PrefetchHooks Function()
    >;
i0.Index get favoritesUserKeyIdx => i0.Index(
  'favorites_user_key_idx',
  'CREATE UNIQUE INDEX favorites_user_key_idx ON favorites (user_id, product_key)',
);

class $FavoriteProductsTable extends i2.FavoriteProducts
    with i0.TableInfo<$FavoriteProductsTable, i1.FavoriteRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoriteProductsTable(this.attachedDatabase, [this._alias]);
  static const i0.VerificationMeta _idMeta = const i0.VerificationMeta('id');
  @override
  late final i0.GeneratedColumn<String> id = i0.GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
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
  static const i0.VerificationMeta _updatedAtMeta = const i0.VerificationMeta(
    'updatedAt',
  );
  @override
  late final i0.GeneratedColumn<DateTime> updatedAt =
      i0.GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: i0.DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const i0.VerificationMeta _deletedAtMeta = const i0.VerificationMeta(
    'deletedAt',
  );
  @override
  late final i0.GeneratedColumn<DateTime> deletedAt =
      i0.GeneratedColumn<DateTime>(
        'deleted_at',
        aliasedName,
        true,
        type: i0.DriftSqlType.dateTime,
        requiredDuringInsert: false,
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
    id,
    userId,
    productKey,
    productSnapshot,
    updatedAt,
    deletedAt,
    pending,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorites';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.FavoriteRow> instance, {
    bool isInserting = false,
  }) {
    final context = i0.VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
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
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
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
  Set<i0.GeneratedColumn> get $primaryKey => {id};
  @override
  i1.FavoriteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.FavoriteRow(
      id: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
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
      updatedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      pending: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}pending'],
      )!,
    );
  }

  @override
  $FavoriteProductsTable createAlias(String alias) {
    return $FavoriteProductsTable(attachedDatabase, alias);
  }
}

class FavoriteRow extends i0.DataClass
    implements i0.Insertable<i1.FavoriteRow> {
  final String id;
  final String userId;
  final String productKey;
  final String productSnapshot;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// True from the user's change until the server has taken it (FR-013); sync sends these rows.
  final bool pending;
  const FavoriteRow({
    required this.id,
    required this.userId,
    required this.productKey,
    required this.productSnapshot,
    required this.updatedAt,
    this.deletedAt,
    required this.pending,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['id'] = i0.Variable<String>(id);
    map['user_id'] = i0.Variable<String>(userId);
    map['product_key'] = i0.Variable<String>(productKey);
    map['product_snapshot'] = i0.Variable<String>(productSnapshot);
    map['updated_at'] = i0.Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = i0.Variable<DateTime>(deletedAt);
    }
    map['pending'] = i0.Variable<bool>(pending);
    return map;
  }

  i1.FavoriteProductsCompanion toCompanion(bool nullToAbsent) {
    return i1.FavoriteProductsCompanion(
      id: i0.Value(id),
      userId: i0.Value(userId),
      productKey: i0.Value(productKey),
      productSnapshot: i0.Value(productSnapshot),
      updatedAt: i0.Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(deletedAt),
      pending: i0.Value(pending),
    );
  }

  factory FavoriteRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return FavoriteRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      productKey: serializer.fromJson<String>(json['productKey']),
      productSnapshot: serializer.fromJson<String>(json['productSnapshot']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      pending: serializer.fromJson<bool>(json['pending']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'productKey': serializer.toJson<String>(productKey),
      'productSnapshot': serializer.toJson<String>(productSnapshot),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'pending': serializer.toJson<bool>(pending),
    };
  }

  i1.FavoriteRow copyWith({
    String? id,
    String? userId,
    String? productKey,
    String? productSnapshot,
    DateTime? updatedAt,
    i0.Value<DateTime?> deletedAt = const i0.Value.absent(),
    bool? pending,
  }) => i1.FavoriteRow(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    productKey: productKey ?? this.productKey,
    productSnapshot: productSnapshot ?? this.productSnapshot,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    pending: pending ?? this.pending,
  );
  FavoriteRow copyWithCompanion(i1.FavoriteProductsCompanion data) {
    return FavoriteRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      productKey: data.productKey.present
          ? data.productKey.value
          : this.productKey,
      productSnapshot: data.productSnapshot.present
          ? data.productSnapshot.value
          : this.productSnapshot,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      pending: data.pending.present ? data.pending.value : this.pending,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('productKey: $productKey, ')
          ..write('productSnapshot: $productSnapshot, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('pending: $pending')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    productKey,
    productSnapshot,
    updatedAt,
    deletedAt,
    pending,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.FavoriteRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.productKey == this.productKey &&
          other.productSnapshot == this.productSnapshot &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.pending == this.pending);
}

class FavoriteProductsCompanion extends i0.UpdateCompanion<i1.FavoriteRow> {
  final i0.Value<String> id;
  final i0.Value<String> userId;
  final i0.Value<String> productKey;
  final i0.Value<String> productSnapshot;
  final i0.Value<DateTime> updatedAt;
  final i0.Value<DateTime?> deletedAt;
  final i0.Value<bool> pending;
  final i0.Value<int> rowid;
  const FavoriteProductsCompanion({
    this.id = const i0.Value.absent(),
    this.userId = const i0.Value.absent(),
    this.productKey = const i0.Value.absent(),
    this.productSnapshot = const i0.Value.absent(),
    this.updatedAt = const i0.Value.absent(),
    this.deletedAt = const i0.Value.absent(),
    this.pending = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  FavoriteProductsCompanion.insert({
    required String id,
    required String userId,
    required String productKey,
    required String productSnapshot,
    required DateTime updatedAt,
    this.deletedAt = const i0.Value.absent(),
    this.pending = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : id = i0.Value(id),
       userId = i0.Value(userId),
       productKey = i0.Value(productKey),
       productSnapshot = i0.Value(productSnapshot),
       updatedAt = i0.Value(updatedAt);
  static i0.Insertable<i1.FavoriteRow> custom({
    i0.Expression<String>? id,
    i0.Expression<String>? userId,
    i0.Expression<String>? productKey,
    i0.Expression<String>? productSnapshot,
    i0.Expression<DateTime>? updatedAt,
    i0.Expression<DateTime>? deletedAt,
    i0.Expression<bool>? pending,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (productKey != null) 'product_key': productKey,
      if (productSnapshot != null) 'product_snapshot': productSnapshot,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (pending != null) 'pending': pending,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.FavoriteProductsCompanion copyWith({
    i0.Value<String>? id,
    i0.Value<String>? userId,
    i0.Value<String>? productKey,
    i0.Value<String>? productSnapshot,
    i0.Value<DateTime>? updatedAt,
    i0.Value<DateTime?>? deletedAt,
    i0.Value<bool>? pending,
    i0.Value<int>? rowid,
  }) {
    return i1.FavoriteProductsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      productKey: productKey ?? this.productKey,
      productSnapshot: productSnapshot ?? this.productSnapshot,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      pending: pending ?? this.pending,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (id.present) {
      map['id'] = i0.Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = i0.Variable<String>(userId.value);
    }
    if (productKey.present) {
      map['product_key'] = i0.Variable<String>(productKey.value);
    }
    if (productSnapshot.present) {
      map['product_snapshot'] = i0.Variable<String>(productSnapshot.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = i0.Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = i0.Variable<DateTime>(deletedAt.value);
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
    return (StringBuffer('FavoriteProductsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('productKey: $productKey, ')
          ..write('productSnapshot: $productSnapshot, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('pending: $pending, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}
