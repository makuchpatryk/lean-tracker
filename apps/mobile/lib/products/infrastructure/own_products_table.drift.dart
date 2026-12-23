// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/products/infrastructure/own_products_table.drift.dart'
    as i1;
import 'package:lean_tracker/products/infrastructure/own_products_table.dart'
    as i2;
import 'package:drift/src/runtime/query_builder/query_builder.dart' as i3;

typedef $$OwnProductsTableCreateCompanionBuilder =
    i1.OwnProductsCompanion Function({
      required String id,
      required String userId,
      required String name,
      i0.Value<String?> brand,
      i0.Value<String?> barcode,
      required String baseUnit,
      required double kcalPer100,
      required double proteinPer100,
      required double fatPer100,
      required double carbsPer100,
      i0.Value<double?> servingSize,
      i0.Value<bool> isShared,
      required DateTime updatedAt,
      i0.Value<DateTime?> deletedAt,
      i0.Value<bool> pending,
      i0.Value<int> rowid,
    });
typedef $$OwnProductsTableUpdateCompanionBuilder =
    i1.OwnProductsCompanion Function({
      i0.Value<String> id,
      i0.Value<String> userId,
      i0.Value<String> name,
      i0.Value<String?> brand,
      i0.Value<String?> barcode,
      i0.Value<String> baseUnit,
      i0.Value<double> kcalPer100,
      i0.Value<double> proteinPer100,
      i0.Value<double> fatPer100,
      i0.Value<double> carbsPer100,
      i0.Value<double?> servingSize,
      i0.Value<bool> isShared,
      i0.Value<DateTime> updatedAt,
      i0.Value<DateTime?> deletedAt,
      i0.Value<bool> pending,
      i0.Value<int> rowid,
    });

class $$OwnProductsTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$OwnProductsTable> {
  $$OwnProductsTableFilterComposer({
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

  i0.ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get barcode => $composableBuilder(
    column: $table.barcode,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get baseUnit => $composableBuilder(
    column: $table.baseUnit,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<double> get kcalPer100 => $composableBuilder(
    column: $table.kcalPer100,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<double> get proteinPer100 => $composableBuilder(
    column: $table.proteinPer100,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<double> get fatPer100 => $composableBuilder(
    column: $table.fatPer100,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<double> get carbsPer100 => $composableBuilder(
    column: $table.carbsPer100,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<double> get servingSize => $composableBuilder(
    column: $table.servingSize,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get isShared => $composableBuilder(
    column: $table.isShared,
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

class $$OwnProductsTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$OwnProductsTable> {
  $$OwnProductsTableOrderingComposer({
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

  i0.ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get barcode => $composableBuilder(
    column: $table.barcode,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get baseUnit => $composableBuilder(
    column: $table.baseUnit,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<double> get kcalPer100 => $composableBuilder(
    column: $table.kcalPer100,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<double> get proteinPer100 => $composableBuilder(
    column: $table.proteinPer100,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<double> get fatPer100 => $composableBuilder(
    column: $table.fatPer100,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<double> get carbsPer100 => $composableBuilder(
    column: $table.carbsPer100,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<double> get servingSize => $composableBuilder(
    column: $table.servingSize,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get isShared => $composableBuilder(
    column: $table.isShared,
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

class $$OwnProductsTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$OwnProductsTable> {
  $$OwnProductsTableAnnotationComposer({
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

  i0.GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  i0.GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

  i0.GeneratedColumn<String> get barcode =>
      $composableBuilder(column: $table.barcode, builder: (column) => column);

  i0.GeneratedColumn<String> get baseUnit =>
      $composableBuilder(column: $table.baseUnit, builder: (column) => column);

  i0.GeneratedColumn<double> get kcalPer100 => $composableBuilder(
    column: $table.kcalPer100,
    builder: (column) => column,
  );

  i0.GeneratedColumn<double> get proteinPer100 => $composableBuilder(
    column: $table.proteinPer100,
    builder: (column) => column,
  );

  i0.GeneratedColumn<double> get fatPer100 =>
      $composableBuilder(column: $table.fatPer100, builder: (column) => column);

  i0.GeneratedColumn<double> get carbsPer100 => $composableBuilder(
    column: $table.carbsPer100,
    builder: (column) => column,
  );

  i0.GeneratedColumn<double> get servingSize => $composableBuilder(
    column: $table.servingSize,
    builder: (column) => column,
  );

  i0.GeneratedColumn<bool> get isShared =>
      $composableBuilder(column: $table.isShared, builder: (column) => column);

  i0.GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  i0.GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  i0.GeneratedColumn<bool> get pending =>
      $composableBuilder(column: $table.pending, builder: (column) => column);
}

class $$OwnProductsTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.$OwnProductsTable,
          i1.OwnProductRow,
          i1.$$OwnProductsTableFilterComposer,
          i1.$$OwnProductsTableOrderingComposer,
          i1.$$OwnProductsTableAnnotationComposer,
          $$OwnProductsTableCreateCompanionBuilder,
          $$OwnProductsTableUpdateCompanionBuilder,
          (
            i1.OwnProductRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.$OwnProductsTable,
              i1.OwnProductRow
            >,
          ),
          i1.OwnProductRow,
          i0.PrefetchHooks Function()
        > {
  $$OwnProductsTableTableManager(
    i0.GeneratedDatabase db,
    i1.$OwnProductsTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$$OwnProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$$OwnProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$$OwnProductsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> id = const i0.Value.absent(),
                i0.Value<String> userId = const i0.Value.absent(),
                i0.Value<String> name = const i0.Value.absent(),
                i0.Value<String?> brand = const i0.Value.absent(),
                i0.Value<String?> barcode = const i0.Value.absent(),
                i0.Value<String> baseUnit = const i0.Value.absent(),
                i0.Value<double> kcalPer100 = const i0.Value.absent(),
                i0.Value<double> proteinPer100 = const i0.Value.absent(),
                i0.Value<double> fatPer100 = const i0.Value.absent(),
                i0.Value<double> carbsPer100 = const i0.Value.absent(),
                i0.Value<double?> servingSize = const i0.Value.absent(),
                i0.Value<bool> isShared = const i0.Value.absent(),
                i0.Value<DateTime> updatedAt = const i0.Value.absent(),
                i0.Value<DateTime?> deletedAt = const i0.Value.absent(),
                i0.Value<bool> pending = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.OwnProductsCompanion(
                id: id,
                userId: userId,
                name: name,
                brand: brand,
                barcode: barcode,
                baseUnit: baseUnit,
                kcalPer100: kcalPer100,
                proteinPer100: proteinPer100,
                fatPer100: fatPer100,
                carbsPer100: carbsPer100,
                servingSize: servingSize,
                isShared: isShared,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                pending: pending,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String name,
                i0.Value<String?> brand = const i0.Value.absent(),
                i0.Value<String?> barcode = const i0.Value.absent(),
                required String baseUnit,
                required double kcalPer100,
                required double proteinPer100,
                required double fatPer100,
                required double carbsPer100,
                i0.Value<double?> servingSize = const i0.Value.absent(),
                i0.Value<bool> isShared = const i0.Value.absent(),
                required DateTime updatedAt,
                i0.Value<DateTime?> deletedAt = const i0.Value.absent(),
                i0.Value<bool> pending = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.OwnProductsCompanion.insert(
                id: id,
                userId: userId,
                name: name,
                brand: brand,
                barcode: barcode,
                baseUnit: baseUnit,
                kcalPer100: kcalPer100,
                proteinPer100: proteinPer100,
                fatPer100: fatPer100,
                carbsPer100: carbsPer100,
                servingSize: servingSize,
                isShared: isShared,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                pending: pending,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<i1.$OwnProductsTable, i1.OwnProductRow>(table),
                  i0.BaseReferences<
                    i0.GeneratedDatabase,
                    i1.$OwnProductsTable,
                    i1.OwnProductRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OwnProductsTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.$OwnProductsTable,
      i1.OwnProductRow,
      i1.$$OwnProductsTableFilterComposer,
      i1.$$OwnProductsTableOrderingComposer,
      i1.$$OwnProductsTableAnnotationComposer,
      $$OwnProductsTableCreateCompanionBuilder,
      $$OwnProductsTableUpdateCompanionBuilder,
      (
        i1.OwnProductRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.$OwnProductsTable,
          i1.OwnProductRow
        >,
      ),
      i1.OwnProductRow,
      i0.PrefetchHooks Function()
    >;
i0.Index get ownProductsUserBarcodeIdx => i0.Index(
  'own_products_user_barcode_idx',
  'CREATE INDEX own_products_user_barcode_idx ON own_products (user_id, barcode)',
);

class $OwnProductsTable extends i2.OwnProducts
    with i0.TableInfo<$OwnProductsTable, i1.OwnProductRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OwnProductsTable(this.attachedDatabase, [this._alias]);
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
  static const i0.VerificationMeta _nameMeta = const i0.VerificationMeta(
    'name',
  );
  @override
  late final i0.GeneratedColumn<String> name = i0.GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _brandMeta = const i0.VerificationMeta(
    'brand',
  );
  @override
  late final i0.GeneratedColumn<String> brand = i0.GeneratedColumn<String>(
    'brand',
    aliasedName,
    true,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const i0.VerificationMeta _barcodeMeta = const i0.VerificationMeta(
    'barcode',
  );
  @override
  late final i0.GeneratedColumn<String> barcode = i0.GeneratedColumn<String>(
    'barcode',
    aliasedName,
    true,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const i0.VerificationMeta _baseUnitMeta = const i0.VerificationMeta(
    'baseUnit',
  );
  @override
  late final i0.GeneratedColumn<String> baseUnit = i0.GeneratedColumn<String>(
    'base_unit',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _kcalPer100Meta = const i0.VerificationMeta(
    'kcalPer100',
  );
  @override
  late final i0.GeneratedColumn<double> kcalPer100 = i0.GeneratedColumn<double>(
    'kcal_per100',
    aliasedName,
    false,
    type: i0.DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _proteinPer100Meta =
      const i0.VerificationMeta('proteinPer100');
  @override
  late final i0.GeneratedColumn<double> proteinPer100 =
      i0.GeneratedColumn<double>(
        'protein_per100',
        aliasedName,
        false,
        type: i0.DriftSqlType.double,
        requiredDuringInsert: true,
      );
  static const i0.VerificationMeta _fatPer100Meta = const i0.VerificationMeta(
    'fatPer100',
  );
  @override
  late final i0.GeneratedColumn<double> fatPer100 = i0.GeneratedColumn<double>(
    'fat_per100',
    aliasedName,
    false,
    type: i0.DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _carbsPer100Meta = const i0.VerificationMeta(
    'carbsPer100',
  );
  @override
  late final i0.GeneratedColumn<double> carbsPer100 =
      i0.GeneratedColumn<double>(
        'carbs_per100',
        aliasedName,
        false,
        type: i0.DriftSqlType.double,
        requiredDuringInsert: true,
      );
  static const i0.VerificationMeta _servingSizeMeta = const i0.VerificationMeta(
    'servingSize',
  );
  @override
  late final i0.GeneratedColumn<double> servingSize =
      i0.GeneratedColumn<double>(
        'serving_size',
        aliasedName,
        true,
        type: i0.DriftSqlType.double,
        requiredDuringInsert: false,
      );
  static const i0.VerificationMeta _isSharedMeta = const i0.VerificationMeta(
    'isShared',
  );
  @override
  late final i0.GeneratedColumn<bool> isShared = i0.GeneratedColumn<bool>(
    'is_shared',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: i0.GeneratedColumn.constraintIsAlways(
      'CHECK ("is_shared" IN (0, 1))',
    ),
    defaultValue: const i3.Constant(false),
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
    name,
    brand,
    barcode,
    baseUnit,
    kcalPer100,
    proteinPer100,
    fatPer100,
    carbsPer100,
    servingSize,
    isShared,
    updatedAt,
    deletedAt,
    pending,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'own_products';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.OwnProductRow> instance, {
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
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('brand')) {
      context.handle(
        _brandMeta,
        brand.isAcceptableOrUnknown(data['brand']!, _brandMeta),
      );
    }
    if (data.containsKey('barcode')) {
      context.handle(
        _barcodeMeta,
        barcode.isAcceptableOrUnknown(data['barcode']!, _barcodeMeta),
      );
    }
    if (data.containsKey('base_unit')) {
      context.handle(
        _baseUnitMeta,
        baseUnit.isAcceptableOrUnknown(data['base_unit']!, _baseUnitMeta),
      );
    } else if (isInserting) {
      context.missing(_baseUnitMeta);
    }
    if (data.containsKey('kcal_per100')) {
      context.handle(
        _kcalPer100Meta,
        kcalPer100.isAcceptableOrUnknown(data['kcal_per100']!, _kcalPer100Meta),
      );
    } else if (isInserting) {
      context.missing(_kcalPer100Meta);
    }
    if (data.containsKey('protein_per100')) {
      context.handle(
        _proteinPer100Meta,
        proteinPer100.isAcceptableOrUnknown(
          data['protein_per100']!,
          _proteinPer100Meta,
        ),
      );
    } else if (isInserting) {
      context.missing(_proteinPer100Meta);
    }
    if (data.containsKey('fat_per100')) {
      context.handle(
        _fatPer100Meta,
        fatPer100.isAcceptableOrUnknown(data['fat_per100']!, _fatPer100Meta),
      );
    } else if (isInserting) {
      context.missing(_fatPer100Meta);
    }
    if (data.containsKey('carbs_per100')) {
      context.handle(
        _carbsPer100Meta,
        carbsPer100.isAcceptableOrUnknown(
          data['carbs_per100']!,
          _carbsPer100Meta,
        ),
      );
    } else if (isInserting) {
      context.missing(_carbsPer100Meta);
    }
    if (data.containsKey('serving_size')) {
      context.handle(
        _servingSizeMeta,
        servingSize.isAcceptableOrUnknown(
          data['serving_size']!,
          _servingSizeMeta,
        ),
      );
    }
    if (data.containsKey('is_shared')) {
      context.handle(
        _isSharedMeta,
        isShared.isAcceptableOrUnknown(data['is_shared']!, _isSharedMeta),
      );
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
  i1.OwnProductRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.OwnProductRow(
      id: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      brand: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}brand'],
      ),
      barcode: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}barcode'],
      ),
      baseUnit: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}base_unit'],
      )!,
      kcalPer100: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.double,
        data['${effectivePrefix}kcal_per100'],
      )!,
      proteinPer100: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.double,
        data['${effectivePrefix}protein_per100'],
      )!,
      fatPer100: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.double,
        data['${effectivePrefix}fat_per100'],
      )!,
      carbsPer100: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.double,
        data['${effectivePrefix}carbs_per100'],
      )!,
      servingSize: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.double,
        data['${effectivePrefix}serving_size'],
      ),
      isShared: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}is_shared'],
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
  $OwnProductsTable createAlias(String alias) {
    return $OwnProductsTable(attachedDatabase, alias);
  }
}

class OwnProductRow extends i0.DataClass
    implements i0.Insertable<i1.OwnProductRow> {
  final String id;
  final String userId;
  final String name;
  final String? brand;
  final String? barcode;
  final String baseUnit;
  final double kcalPer100;
  final double proteinPer100;
  final double fatPer100;
  final double carbsPer100;
  final double? servingSize;
  final bool isShared;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// True from the user's change until the server has taken it (FR-013); sync sends these rows.
  final bool pending;
  const OwnProductRow({
    required this.id,
    required this.userId,
    required this.name,
    this.brand,
    this.barcode,
    required this.baseUnit,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.fatPer100,
    required this.carbsPer100,
    this.servingSize,
    required this.isShared,
    required this.updatedAt,
    this.deletedAt,
    required this.pending,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['id'] = i0.Variable<String>(id);
    map['user_id'] = i0.Variable<String>(userId);
    map['name'] = i0.Variable<String>(name);
    if (!nullToAbsent || brand != null) {
      map['brand'] = i0.Variable<String>(brand);
    }
    if (!nullToAbsent || barcode != null) {
      map['barcode'] = i0.Variable<String>(barcode);
    }
    map['base_unit'] = i0.Variable<String>(baseUnit);
    map['kcal_per100'] = i0.Variable<double>(kcalPer100);
    map['protein_per100'] = i0.Variable<double>(proteinPer100);
    map['fat_per100'] = i0.Variable<double>(fatPer100);
    map['carbs_per100'] = i0.Variable<double>(carbsPer100);
    if (!nullToAbsent || servingSize != null) {
      map['serving_size'] = i0.Variable<double>(servingSize);
    }
    map['is_shared'] = i0.Variable<bool>(isShared);
    map['updated_at'] = i0.Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = i0.Variable<DateTime>(deletedAt);
    }
    map['pending'] = i0.Variable<bool>(pending);
    return map;
  }

  i1.OwnProductsCompanion toCompanion(bool nullToAbsent) {
    return i1.OwnProductsCompanion(
      id: i0.Value(id),
      userId: i0.Value(userId),
      name: i0.Value(name),
      brand: brand == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(brand),
      barcode: barcode == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(barcode),
      baseUnit: i0.Value(baseUnit),
      kcalPer100: i0.Value(kcalPer100),
      proteinPer100: i0.Value(proteinPer100),
      fatPer100: i0.Value(fatPer100),
      carbsPer100: i0.Value(carbsPer100),
      servingSize: servingSize == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(servingSize),
      isShared: i0.Value(isShared),
      updatedAt: i0.Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(deletedAt),
      pending: i0.Value(pending),
    );
  }

  factory OwnProductRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return OwnProductRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      name: serializer.fromJson<String>(json['name']),
      brand: serializer.fromJson<String?>(json['brand']),
      barcode: serializer.fromJson<String?>(json['barcode']),
      baseUnit: serializer.fromJson<String>(json['baseUnit']),
      kcalPer100: serializer.fromJson<double>(json['kcalPer100']),
      proteinPer100: serializer.fromJson<double>(json['proteinPer100']),
      fatPer100: serializer.fromJson<double>(json['fatPer100']),
      carbsPer100: serializer.fromJson<double>(json['carbsPer100']),
      servingSize: serializer.fromJson<double?>(json['servingSize']),
      isShared: serializer.fromJson<bool>(json['isShared']),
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
      'name': serializer.toJson<String>(name),
      'brand': serializer.toJson<String?>(brand),
      'barcode': serializer.toJson<String?>(barcode),
      'baseUnit': serializer.toJson<String>(baseUnit),
      'kcalPer100': serializer.toJson<double>(kcalPer100),
      'proteinPer100': serializer.toJson<double>(proteinPer100),
      'fatPer100': serializer.toJson<double>(fatPer100),
      'carbsPer100': serializer.toJson<double>(carbsPer100),
      'servingSize': serializer.toJson<double?>(servingSize),
      'isShared': serializer.toJson<bool>(isShared),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'pending': serializer.toJson<bool>(pending),
    };
  }

  i1.OwnProductRow copyWith({
    String? id,
    String? userId,
    String? name,
    i0.Value<String?> brand = const i0.Value.absent(),
    i0.Value<String?> barcode = const i0.Value.absent(),
    String? baseUnit,
    double? kcalPer100,
    double? proteinPer100,
    double? fatPer100,
    double? carbsPer100,
    i0.Value<double?> servingSize = const i0.Value.absent(),
    bool? isShared,
    DateTime? updatedAt,
    i0.Value<DateTime?> deletedAt = const i0.Value.absent(),
    bool? pending,
  }) => i1.OwnProductRow(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    name: name ?? this.name,
    brand: brand.present ? brand.value : this.brand,
    barcode: barcode.present ? barcode.value : this.barcode,
    baseUnit: baseUnit ?? this.baseUnit,
    kcalPer100: kcalPer100 ?? this.kcalPer100,
    proteinPer100: proteinPer100 ?? this.proteinPer100,
    fatPer100: fatPer100 ?? this.fatPer100,
    carbsPer100: carbsPer100 ?? this.carbsPer100,
    servingSize: servingSize.present ? servingSize.value : this.servingSize,
    isShared: isShared ?? this.isShared,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    pending: pending ?? this.pending,
  );
  OwnProductRow copyWithCompanion(i1.OwnProductsCompanion data) {
    return OwnProductRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      name: data.name.present ? data.name.value : this.name,
      brand: data.brand.present ? data.brand.value : this.brand,
      barcode: data.barcode.present ? data.barcode.value : this.barcode,
      baseUnit: data.baseUnit.present ? data.baseUnit.value : this.baseUnit,
      kcalPer100: data.kcalPer100.present
          ? data.kcalPer100.value
          : this.kcalPer100,
      proteinPer100: data.proteinPer100.present
          ? data.proteinPer100.value
          : this.proteinPer100,
      fatPer100: data.fatPer100.present ? data.fatPer100.value : this.fatPer100,
      carbsPer100: data.carbsPer100.present
          ? data.carbsPer100.value
          : this.carbsPer100,
      servingSize: data.servingSize.present
          ? data.servingSize.value
          : this.servingSize,
      isShared: data.isShared.present ? data.isShared.value : this.isShared,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      pending: data.pending.present ? data.pending.value : this.pending,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OwnProductRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('name: $name, ')
          ..write('brand: $brand, ')
          ..write('barcode: $barcode, ')
          ..write('baseUnit: $baseUnit, ')
          ..write('kcalPer100: $kcalPer100, ')
          ..write('proteinPer100: $proteinPer100, ')
          ..write('fatPer100: $fatPer100, ')
          ..write('carbsPer100: $carbsPer100, ')
          ..write('servingSize: $servingSize, ')
          ..write('isShared: $isShared, ')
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
    name,
    brand,
    barcode,
    baseUnit,
    kcalPer100,
    proteinPer100,
    fatPer100,
    carbsPer100,
    servingSize,
    isShared,
    updatedAt,
    deletedAt,
    pending,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.OwnProductRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.name == this.name &&
          other.brand == this.brand &&
          other.barcode == this.barcode &&
          other.baseUnit == this.baseUnit &&
          other.kcalPer100 == this.kcalPer100 &&
          other.proteinPer100 == this.proteinPer100 &&
          other.fatPer100 == this.fatPer100 &&
          other.carbsPer100 == this.carbsPer100 &&
          other.servingSize == this.servingSize &&
          other.isShared == this.isShared &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.pending == this.pending);
}

class OwnProductsCompanion extends i0.UpdateCompanion<i1.OwnProductRow> {
  final i0.Value<String> id;
  final i0.Value<String> userId;
  final i0.Value<String> name;
  final i0.Value<String?> brand;
  final i0.Value<String?> barcode;
  final i0.Value<String> baseUnit;
  final i0.Value<double> kcalPer100;
  final i0.Value<double> proteinPer100;
  final i0.Value<double> fatPer100;
  final i0.Value<double> carbsPer100;
  final i0.Value<double?> servingSize;
  final i0.Value<bool> isShared;
  final i0.Value<DateTime> updatedAt;
  final i0.Value<DateTime?> deletedAt;
  final i0.Value<bool> pending;
  final i0.Value<int> rowid;
  const OwnProductsCompanion({
    this.id = const i0.Value.absent(),
    this.userId = const i0.Value.absent(),
    this.name = const i0.Value.absent(),
    this.brand = const i0.Value.absent(),
    this.barcode = const i0.Value.absent(),
    this.baseUnit = const i0.Value.absent(),
    this.kcalPer100 = const i0.Value.absent(),
    this.proteinPer100 = const i0.Value.absent(),
    this.fatPer100 = const i0.Value.absent(),
    this.carbsPer100 = const i0.Value.absent(),
    this.servingSize = const i0.Value.absent(),
    this.isShared = const i0.Value.absent(),
    this.updatedAt = const i0.Value.absent(),
    this.deletedAt = const i0.Value.absent(),
    this.pending = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  OwnProductsCompanion.insert({
    required String id,
    required String userId,
    required String name,
    this.brand = const i0.Value.absent(),
    this.barcode = const i0.Value.absent(),
    required String baseUnit,
    required double kcalPer100,
    required double proteinPer100,
    required double fatPer100,
    required double carbsPer100,
    this.servingSize = const i0.Value.absent(),
    this.isShared = const i0.Value.absent(),
    required DateTime updatedAt,
    this.deletedAt = const i0.Value.absent(),
    this.pending = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : id = i0.Value(id),
       userId = i0.Value(userId),
       name = i0.Value(name),
       baseUnit = i0.Value(baseUnit),
       kcalPer100 = i0.Value(kcalPer100),
       proteinPer100 = i0.Value(proteinPer100),
       fatPer100 = i0.Value(fatPer100),
       carbsPer100 = i0.Value(carbsPer100),
       updatedAt = i0.Value(updatedAt);
  static i0.Insertable<i1.OwnProductRow> custom({
    i0.Expression<String>? id,
    i0.Expression<String>? userId,
    i0.Expression<String>? name,
    i0.Expression<String>? brand,
    i0.Expression<String>? barcode,
    i0.Expression<String>? baseUnit,
    i0.Expression<double>? kcalPer100,
    i0.Expression<double>? proteinPer100,
    i0.Expression<double>? fatPer100,
    i0.Expression<double>? carbsPer100,
    i0.Expression<double>? servingSize,
    i0.Expression<bool>? isShared,
    i0.Expression<DateTime>? updatedAt,
    i0.Expression<DateTime>? deletedAt,
    i0.Expression<bool>? pending,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (name != null) 'name': name,
      if (brand != null) 'brand': brand,
      if (barcode != null) 'barcode': barcode,
      if (baseUnit != null) 'base_unit': baseUnit,
      if (kcalPer100 != null) 'kcal_per100': kcalPer100,
      if (proteinPer100 != null) 'protein_per100': proteinPer100,
      if (fatPer100 != null) 'fat_per100': fatPer100,
      if (carbsPer100 != null) 'carbs_per100': carbsPer100,
      if (servingSize != null) 'serving_size': servingSize,
      if (isShared != null) 'is_shared': isShared,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (pending != null) 'pending': pending,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.OwnProductsCompanion copyWith({
    i0.Value<String>? id,
    i0.Value<String>? userId,
    i0.Value<String>? name,
    i0.Value<String?>? brand,
    i0.Value<String?>? barcode,
    i0.Value<String>? baseUnit,
    i0.Value<double>? kcalPer100,
    i0.Value<double>? proteinPer100,
    i0.Value<double>? fatPer100,
    i0.Value<double>? carbsPer100,
    i0.Value<double?>? servingSize,
    i0.Value<bool>? isShared,
    i0.Value<DateTime>? updatedAt,
    i0.Value<DateTime?>? deletedAt,
    i0.Value<bool>? pending,
    i0.Value<int>? rowid,
  }) {
    return i1.OwnProductsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      barcode: barcode ?? this.barcode,
      baseUnit: baseUnit ?? this.baseUnit,
      kcalPer100: kcalPer100 ?? this.kcalPer100,
      proteinPer100: proteinPer100 ?? this.proteinPer100,
      fatPer100: fatPer100 ?? this.fatPer100,
      carbsPer100: carbsPer100 ?? this.carbsPer100,
      servingSize: servingSize ?? this.servingSize,
      isShared: isShared ?? this.isShared,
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
    if (name.present) {
      map['name'] = i0.Variable<String>(name.value);
    }
    if (brand.present) {
      map['brand'] = i0.Variable<String>(brand.value);
    }
    if (barcode.present) {
      map['barcode'] = i0.Variable<String>(barcode.value);
    }
    if (baseUnit.present) {
      map['base_unit'] = i0.Variable<String>(baseUnit.value);
    }
    if (kcalPer100.present) {
      map['kcal_per100'] = i0.Variable<double>(kcalPer100.value);
    }
    if (proteinPer100.present) {
      map['protein_per100'] = i0.Variable<double>(proteinPer100.value);
    }
    if (fatPer100.present) {
      map['fat_per100'] = i0.Variable<double>(fatPer100.value);
    }
    if (carbsPer100.present) {
      map['carbs_per100'] = i0.Variable<double>(carbsPer100.value);
    }
    if (servingSize.present) {
      map['serving_size'] = i0.Variable<double>(servingSize.value);
    }
    if (isShared.present) {
      map['is_shared'] = i0.Variable<bool>(isShared.value);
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
    return (StringBuffer('OwnProductsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('name: $name, ')
          ..write('brand: $brand, ')
          ..write('barcode: $barcode, ')
          ..write('baseUnit: $baseUnit, ')
          ..write('kcalPer100: $kcalPer100, ')
          ..write('proteinPer100: $proteinPer100, ')
          ..write('fatPer100: $fatPer100, ')
          ..write('carbsPer100: $carbsPer100, ')
          ..write('servingSize: $servingSize, ')
          ..write('isShared: $isShared, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('pending: $pending, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}
