// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/products/infrastructure/off_products_table.drift.dart'
    as i1;
import 'package:lean_tracker/products/infrastructure/off_products_table.dart'
    as i2;
import 'package:drift/src/runtime/query_builder/query_builder.dart' as i3;

typedef $$OffProductsTableCreateCompanionBuilder =
    i1.OffProductsCompanion Function({
      required String userId,
      required String barcode,
      required String id,
      required String name,
      i0.Value<String?> brand,
      required String baseUnit,
      required double kcalPer100,
      required double proteinPer100,
      required double fatPer100,
      required double carbsPer100,
      i0.Value<double?> servingSize,
      required String searchName,
      required DateTime usedAt,
      i0.Value<bool> logged,
      i0.Value<int> rowid,
    });
typedef $$OffProductsTableUpdateCompanionBuilder =
    i1.OffProductsCompanion Function({
      i0.Value<String> userId,
      i0.Value<String> barcode,
      i0.Value<String> id,
      i0.Value<String> name,
      i0.Value<String?> brand,
      i0.Value<String> baseUnit,
      i0.Value<double> kcalPer100,
      i0.Value<double> proteinPer100,
      i0.Value<double> fatPer100,
      i0.Value<double> carbsPer100,
      i0.Value<double?> servingSize,
      i0.Value<String> searchName,
      i0.Value<DateTime> usedAt,
      i0.Value<bool> logged,
      i0.Value<int> rowid,
    });

class $$OffProductsTableFilterComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$OffProductsTable> {
  $$OffProductsTableFilterComposer({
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

  i0.ColumnFilters<String> get barcode => $composableBuilder(
    column: $table.barcode,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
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

  i0.ColumnFilters<String> get searchName => $composableBuilder(
    column: $table.searchName,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<DateTime> get usedAt => $composableBuilder(
    column: $table.usedAt,
    builder: (column) => i0.ColumnFilters(column),
  );

  i0.ColumnFilters<bool> get logged => $composableBuilder(
    column: $table.logged,
    builder: (column) => i0.ColumnFilters(column),
  );
}

class $$OffProductsTableOrderingComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$OffProductsTable> {
  $$OffProductsTableOrderingComposer({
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

  i0.ColumnOrderings<String> get barcode => $composableBuilder(
    column: $table.barcode,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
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

  i0.ColumnOrderings<String> get searchName => $composableBuilder(
    column: $table.searchName,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<DateTime> get usedAt => $composableBuilder(
    column: $table.usedAt,
    builder: (column) => i0.ColumnOrderings(column),
  );

  i0.ColumnOrderings<bool> get logged => $composableBuilder(
    column: $table.logged,
    builder: (column) => i0.ColumnOrderings(column),
  );
}

class $$OffProductsTableAnnotationComposer
    extends i0.Composer<i0.GeneratedDatabase, i1.$OffProductsTable> {
  $$OffProductsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  i0.GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  i0.GeneratedColumn<String> get barcode =>
      $composableBuilder(column: $table.barcode, builder: (column) => column);

  i0.GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  i0.GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  i0.GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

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

  i0.GeneratedColumn<String> get searchName => $composableBuilder(
    column: $table.searchName,
    builder: (column) => column,
  );

  i0.GeneratedColumn<DateTime> get usedAt =>
      $composableBuilder(column: $table.usedAt, builder: (column) => column);

  i0.GeneratedColumn<bool> get logged =>
      $composableBuilder(column: $table.logged, builder: (column) => column);
}

class $$OffProductsTableTableManager
    extends
        i0.RootTableManager<
          i0.GeneratedDatabase,
          i1.$OffProductsTable,
          i1.OffProductRow,
          i1.$$OffProductsTableFilterComposer,
          i1.$$OffProductsTableOrderingComposer,
          i1.$$OffProductsTableAnnotationComposer,
          $$OffProductsTableCreateCompanionBuilder,
          $$OffProductsTableUpdateCompanionBuilder,
          (
            i1.OffProductRow,
            i0.BaseReferences<
              i0.GeneratedDatabase,
              i1.$OffProductsTable,
              i1.OffProductRow
            >,
          ),
          i1.OffProductRow,
          i0.PrefetchHooks Function()
        > {
  $$OffProductsTableTableManager(
    i0.GeneratedDatabase db,
    i1.$OffProductsTable table,
  ) : super(
        i0.TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              i1.$$OffProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              i1.$$OffProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              i1.$$OffProductsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                i0.Value<String> userId = const i0.Value.absent(),
                i0.Value<String> barcode = const i0.Value.absent(),
                i0.Value<String> id = const i0.Value.absent(),
                i0.Value<String> name = const i0.Value.absent(),
                i0.Value<String?> brand = const i0.Value.absent(),
                i0.Value<String> baseUnit = const i0.Value.absent(),
                i0.Value<double> kcalPer100 = const i0.Value.absent(),
                i0.Value<double> proteinPer100 = const i0.Value.absent(),
                i0.Value<double> fatPer100 = const i0.Value.absent(),
                i0.Value<double> carbsPer100 = const i0.Value.absent(),
                i0.Value<double?> servingSize = const i0.Value.absent(),
                i0.Value<String> searchName = const i0.Value.absent(),
                i0.Value<DateTime> usedAt = const i0.Value.absent(),
                i0.Value<bool> logged = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.OffProductsCompanion(
                userId: userId,
                barcode: barcode,
                id: id,
                name: name,
                brand: brand,
                baseUnit: baseUnit,
                kcalPer100: kcalPer100,
                proteinPer100: proteinPer100,
                fatPer100: fatPer100,
                carbsPer100: carbsPer100,
                servingSize: servingSize,
                searchName: searchName,
                usedAt: usedAt,
                logged: logged,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                required String barcode,
                required String id,
                required String name,
                i0.Value<String?> brand = const i0.Value.absent(),
                required String baseUnit,
                required double kcalPer100,
                required double proteinPer100,
                required double fatPer100,
                required double carbsPer100,
                i0.Value<double?> servingSize = const i0.Value.absent(),
                required String searchName,
                required DateTime usedAt,
                i0.Value<bool> logged = const i0.Value.absent(),
                i0.Value<int> rowid = const i0.Value.absent(),
              }) => i1.OffProductsCompanion.insert(
                userId: userId,
                barcode: barcode,
                id: id,
                name: name,
                brand: brand,
                baseUnit: baseUnit,
                kcalPer100: kcalPer100,
                proteinPer100: proteinPer100,
                fatPer100: fatPer100,
                carbsPer100: carbsPer100,
                servingSize: servingSize,
                searchName: searchName,
                usedAt: usedAt,
                logged: logged,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<i1.$OffProductsTable, i1.OffProductRow>(table),
                  i0.BaseReferences<
                    i0.GeneratedDatabase,
                    i1.$OffProductsTable,
                    i1.OffProductRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OffProductsTableProcessedTableManager =
    i0.ProcessedTableManager<
      i0.GeneratedDatabase,
      i1.$OffProductsTable,
      i1.OffProductRow,
      i1.$$OffProductsTableFilterComposer,
      i1.$$OffProductsTableOrderingComposer,
      i1.$$OffProductsTableAnnotationComposer,
      $$OffProductsTableCreateCompanionBuilder,
      $$OffProductsTableUpdateCompanionBuilder,
      (
        i1.OffProductRow,
        i0.BaseReferences<
          i0.GeneratedDatabase,
          i1.$OffProductsTable,
          i1.OffProductRow
        >,
      ),
      i1.OffProductRow,
      i0.PrefetchHooks Function()
    >;
i0.Index get offProductsUsedAtIdx => i0.Index(
  'off_products_used_at_idx',
  'CREATE INDEX off_products_used_at_idx ON off_products (user_id, used_at)',
);

class $OffProductsTable extends i2.OffProducts
    with i0.TableInfo<$OffProductsTable, i1.OffProductRow> {
  @override
  final i0.GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OffProductsTable(this.attachedDatabase, [this._alias]);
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
  static const i0.VerificationMeta _barcodeMeta = const i0.VerificationMeta(
    'barcode',
  );
  @override
  late final i0.GeneratedColumn<String> barcode = i0.GeneratedColumn<String>(
    'barcode',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _idMeta = const i0.VerificationMeta('id');
  @override
  late final i0.GeneratedColumn<String> id = i0.GeneratedColumn<String>(
    'id',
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
  static const i0.VerificationMeta _searchNameMeta = const i0.VerificationMeta(
    'searchName',
  );
  @override
  late final i0.GeneratedColumn<String> searchName = i0.GeneratedColumn<String>(
    'search_name',
    aliasedName,
    false,
    type: i0.DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _usedAtMeta = const i0.VerificationMeta(
    'usedAt',
  );
  @override
  late final i0.GeneratedColumn<DateTime> usedAt = i0.GeneratedColumn<DateTime>(
    'used_at',
    aliasedName,
    false,
    type: i0.DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const i0.VerificationMeta _loggedMeta = const i0.VerificationMeta(
    'logged',
  );
  @override
  late final i0.GeneratedColumn<bool> logged = i0.GeneratedColumn<bool>(
    'logged',
    aliasedName,
    false,
    type: i0.DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: i0.GeneratedColumn.constraintIsAlways(
      'CHECK ("logged" IN (0, 1))',
    ),
    defaultValue: const i3.Constant(false),
  );
  @override
  List<i0.GeneratedColumn> get $columns => [
    userId,
    barcode,
    id,
    name,
    brand,
    baseUnit,
    kcalPer100,
    proteinPer100,
    fatPer100,
    carbsPer100,
    servingSize,
    searchName,
    usedAt,
    logged,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'off_products';
  @override
  i0.VerificationContext validateIntegrity(
    i0.Insertable<i1.OffProductRow> instance, {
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
    if (data.containsKey('barcode')) {
      context.handle(
        _barcodeMeta,
        barcode.isAcceptableOrUnknown(data['barcode']!, _barcodeMeta),
      );
    } else if (isInserting) {
      context.missing(_barcodeMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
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
    if (data.containsKey('search_name')) {
      context.handle(
        _searchNameMeta,
        searchName.isAcceptableOrUnknown(data['search_name']!, _searchNameMeta),
      );
    } else if (isInserting) {
      context.missing(_searchNameMeta);
    }
    if (data.containsKey('used_at')) {
      context.handle(
        _usedAtMeta,
        usedAt.isAcceptableOrUnknown(data['used_at']!, _usedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_usedAtMeta);
    }
    if (data.containsKey('logged')) {
      context.handle(
        _loggedMeta,
        logged.isAcceptableOrUnknown(data['logged']!, _loggedMeta),
      );
    }
    return context;
  }

  @override
  Set<i0.GeneratedColumn> get $primaryKey => {userId, barcode};
  @override
  i1.OffProductRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return i1.OffProductRow(
      userId: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      barcode: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}barcode'],
      )!,
      id: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      brand: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}brand'],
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
      searchName: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.string,
        data['${effectivePrefix}search_name'],
      )!,
      usedAt: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.dateTime,
        data['${effectivePrefix}used_at'],
      )!,
      logged: attachedDatabase.typeMapping.read(
        i0.DriftSqlType.bool,
        data['${effectivePrefix}logged'],
      )!,
    );
  }

  @override
  $OffProductsTable createAlias(String alias) {
    return $OffProductsTable(attachedDatabase, alias);
  }
}

class OffProductRow extends i0.DataClass
    implements i0.Insertable<i1.OffProductRow> {
  final String userId;
  final String barcode;

  /// The id the API gave the product (derived from the barcode).
  final String id;
  final String name;
  final String? brand;
  final String baseUnit;
  final double kcalPer100;
  final double proteinPer100;
  final double fatPer100;
  final double carbsPer100;
  final double? servingSize;

  /// Lower-cased name and brand, written in Dart: SQLite's LIKE ignores case only for ASCII, so the
  /// offline search matches this column (Polish letters).
  final String searchName;

  /// When the product was last returned by the API or used; the cache drops the oldest first.
  final DateTime usedAt;

  /// True once an entry was logged from the product: it never leaves the cache by the limit.
  final bool logged;
  const OffProductRow({
    required this.userId,
    required this.barcode,
    required this.id,
    required this.name,
    this.brand,
    required this.baseUnit,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.fatPer100,
    required this.carbsPer100,
    this.servingSize,
    required this.searchName,
    required this.usedAt,
    required this.logged,
  });
  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    map['user_id'] = i0.Variable<String>(userId);
    map['barcode'] = i0.Variable<String>(barcode);
    map['id'] = i0.Variable<String>(id);
    map['name'] = i0.Variable<String>(name);
    if (!nullToAbsent || brand != null) {
      map['brand'] = i0.Variable<String>(brand);
    }
    map['base_unit'] = i0.Variable<String>(baseUnit);
    map['kcal_per100'] = i0.Variable<double>(kcalPer100);
    map['protein_per100'] = i0.Variable<double>(proteinPer100);
    map['fat_per100'] = i0.Variable<double>(fatPer100);
    map['carbs_per100'] = i0.Variable<double>(carbsPer100);
    if (!nullToAbsent || servingSize != null) {
      map['serving_size'] = i0.Variable<double>(servingSize);
    }
    map['search_name'] = i0.Variable<String>(searchName);
    map['used_at'] = i0.Variable<DateTime>(usedAt);
    map['logged'] = i0.Variable<bool>(logged);
    return map;
  }

  i1.OffProductsCompanion toCompanion(bool nullToAbsent) {
    return i1.OffProductsCompanion(
      userId: i0.Value(userId),
      barcode: i0.Value(barcode),
      id: i0.Value(id),
      name: i0.Value(name),
      brand: brand == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(brand),
      baseUnit: i0.Value(baseUnit),
      kcalPer100: i0.Value(kcalPer100),
      proteinPer100: i0.Value(proteinPer100),
      fatPer100: i0.Value(fatPer100),
      carbsPer100: i0.Value(carbsPer100),
      servingSize: servingSize == null && nullToAbsent
          ? const i0.Value.absent()
          : i0.Value(servingSize),
      searchName: i0.Value(searchName),
      usedAt: i0.Value(usedAt),
      logged: i0.Value(logged),
    );
  }

  factory OffProductRow.fromJson(
    Map<String, dynamic> json, {
    i0.ValueSerializer? serializer,
  }) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return OffProductRow(
      userId: serializer.fromJson<String>(json['userId']),
      barcode: serializer.fromJson<String>(json['barcode']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      brand: serializer.fromJson<String?>(json['brand']),
      baseUnit: serializer.fromJson<String>(json['baseUnit']),
      kcalPer100: serializer.fromJson<double>(json['kcalPer100']),
      proteinPer100: serializer.fromJson<double>(json['proteinPer100']),
      fatPer100: serializer.fromJson<double>(json['fatPer100']),
      carbsPer100: serializer.fromJson<double>(json['carbsPer100']),
      servingSize: serializer.fromJson<double?>(json['servingSize']),
      searchName: serializer.fromJson<String>(json['searchName']),
      usedAt: serializer.fromJson<DateTime>(json['usedAt']),
      logged: serializer.fromJson<bool>(json['logged']),
    );
  }
  @override
  Map<String, dynamic> toJson({i0.ValueSerializer? serializer}) {
    serializer ??= i0.driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'barcode': serializer.toJson<String>(barcode),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'brand': serializer.toJson<String?>(brand),
      'baseUnit': serializer.toJson<String>(baseUnit),
      'kcalPer100': serializer.toJson<double>(kcalPer100),
      'proteinPer100': serializer.toJson<double>(proteinPer100),
      'fatPer100': serializer.toJson<double>(fatPer100),
      'carbsPer100': serializer.toJson<double>(carbsPer100),
      'servingSize': serializer.toJson<double?>(servingSize),
      'searchName': serializer.toJson<String>(searchName),
      'usedAt': serializer.toJson<DateTime>(usedAt),
      'logged': serializer.toJson<bool>(logged),
    };
  }

  i1.OffProductRow copyWith({
    String? userId,
    String? barcode,
    String? id,
    String? name,
    i0.Value<String?> brand = const i0.Value.absent(),
    String? baseUnit,
    double? kcalPer100,
    double? proteinPer100,
    double? fatPer100,
    double? carbsPer100,
    i0.Value<double?> servingSize = const i0.Value.absent(),
    String? searchName,
    DateTime? usedAt,
    bool? logged,
  }) => i1.OffProductRow(
    userId: userId ?? this.userId,
    barcode: barcode ?? this.barcode,
    id: id ?? this.id,
    name: name ?? this.name,
    brand: brand.present ? brand.value : this.brand,
    baseUnit: baseUnit ?? this.baseUnit,
    kcalPer100: kcalPer100 ?? this.kcalPer100,
    proteinPer100: proteinPer100 ?? this.proteinPer100,
    fatPer100: fatPer100 ?? this.fatPer100,
    carbsPer100: carbsPer100 ?? this.carbsPer100,
    servingSize: servingSize.present ? servingSize.value : this.servingSize,
    searchName: searchName ?? this.searchName,
    usedAt: usedAt ?? this.usedAt,
    logged: logged ?? this.logged,
  );
  OffProductRow copyWithCompanion(i1.OffProductsCompanion data) {
    return OffProductRow(
      userId: data.userId.present ? data.userId.value : this.userId,
      barcode: data.barcode.present ? data.barcode.value : this.barcode,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      brand: data.brand.present ? data.brand.value : this.brand,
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
      searchName: data.searchName.present
          ? data.searchName.value
          : this.searchName,
      usedAt: data.usedAt.present ? data.usedAt.value : this.usedAt,
      logged: data.logged.present ? data.logged.value : this.logged,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OffProductRow(')
          ..write('userId: $userId, ')
          ..write('barcode: $barcode, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('brand: $brand, ')
          ..write('baseUnit: $baseUnit, ')
          ..write('kcalPer100: $kcalPer100, ')
          ..write('proteinPer100: $proteinPer100, ')
          ..write('fatPer100: $fatPer100, ')
          ..write('carbsPer100: $carbsPer100, ')
          ..write('servingSize: $servingSize, ')
          ..write('searchName: $searchName, ')
          ..write('usedAt: $usedAt, ')
          ..write('logged: $logged')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userId,
    barcode,
    id,
    name,
    brand,
    baseUnit,
    kcalPer100,
    proteinPer100,
    fatPer100,
    carbsPer100,
    servingSize,
    searchName,
    usedAt,
    logged,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is i1.OffProductRow &&
          other.userId == this.userId &&
          other.barcode == this.barcode &&
          other.id == this.id &&
          other.name == this.name &&
          other.brand == this.brand &&
          other.baseUnit == this.baseUnit &&
          other.kcalPer100 == this.kcalPer100 &&
          other.proteinPer100 == this.proteinPer100 &&
          other.fatPer100 == this.fatPer100 &&
          other.carbsPer100 == this.carbsPer100 &&
          other.servingSize == this.servingSize &&
          other.searchName == this.searchName &&
          other.usedAt == this.usedAt &&
          other.logged == this.logged);
}

class OffProductsCompanion extends i0.UpdateCompanion<i1.OffProductRow> {
  final i0.Value<String> userId;
  final i0.Value<String> barcode;
  final i0.Value<String> id;
  final i0.Value<String> name;
  final i0.Value<String?> brand;
  final i0.Value<String> baseUnit;
  final i0.Value<double> kcalPer100;
  final i0.Value<double> proteinPer100;
  final i0.Value<double> fatPer100;
  final i0.Value<double> carbsPer100;
  final i0.Value<double?> servingSize;
  final i0.Value<String> searchName;
  final i0.Value<DateTime> usedAt;
  final i0.Value<bool> logged;
  final i0.Value<int> rowid;
  const OffProductsCompanion({
    this.userId = const i0.Value.absent(),
    this.barcode = const i0.Value.absent(),
    this.id = const i0.Value.absent(),
    this.name = const i0.Value.absent(),
    this.brand = const i0.Value.absent(),
    this.baseUnit = const i0.Value.absent(),
    this.kcalPer100 = const i0.Value.absent(),
    this.proteinPer100 = const i0.Value.absent(),
    this.fatPer100 = const i0.Value.absent(),
    this.carbsPer100 = const i0.Value.absent(),
    this.servingSize = const i0.Value.absent(),
    this.searchName = const i0.Value.absent(),
    this.usedAt = const i0.Value.absent(),
    this.logged = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  });
  OffProductsCompanion.insert({
    required String userId,
    required String barcode,
    required String id,
    required String name,
    this.brand = const i0.Value.absent(),
    required String baseUnit,
    required double kcalPer100,
    required double proteinPer100,
    required double fatPer100,
    required double carbsPer100,
    this.servingSize = const i0.Value.absent(),
    required String searchName,
    required DateTime usedAt,
    this.logged = const i0.Value.absent(),
    this.rowid = const i0.Value.absent(),
  }) : userId = i0.Value(userId),
       barcode = i0.Value(barcode),
       id = i0.Value(id),
       name = i0.Value(name),
       baseUnit = i0.Value(baseUnit),
       kcalPer100 = i0.Value(kcalPer100),
       proteinPer100 = i0.Value(proteinPer100),
       fatPer100 = i0.Value(fatPer100),
       carbsPer100 = i0.Value(carbsPer100),
       searchName = i0.Value(searchName),
       usedAt = i0.Value(usedAt);
  static i0.Insertable<i1.OffProductRow> custom({
    i0.Expression<String>? userId,
    i0.Expression<String>? barcode,
    i0.Expression<String>? id,
    i0.Expression<String>? name,
    i0.Expression<String>? brand,
    i0.Expression<String>? baseUnit,
    i0.Expression<double>? kcalPer100,
    i0.Expression<double>? proteinPer100,
    i0.Expression<double>? fatPer100,
    i0.Expression<double>? carbsPer100,
    i0.Expression<double>? servingSize,
    i0.Expression<String>? searchName,
    i0.Expression<DateTime>? usedAt,
    i0.Expression<bool>? logged,
    i0.Expression<int>? rowid,
  }) {
    return i0.RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (barcode != null) 'barcode': barcode,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (brand != null) 'brand': brand,
      if (baseUnit != null) 'base_unit': baseUnit,
      if (kcalPer100 != null) 'kcal_per100': kcalPer100,
      if (proteinPer100 != null) 'protein_per100': proteinPer100,
      if (fatPer100 != null) 'fat_per100': fatPer100,
      if (carbsPer100 != null) 'carbs_per100': carbsPer100,
      if (servingSize != null) 'serving_size': servingSize,
      if (searchName != null) 'search_name': searchName,
      if (usedAt != null) 'used_at': usedAt,
      if (logged != null) 'logged': logged,
      if (rowid != null) 'rowid': rowid,
    });
  }

  i1.OffProductsCompanion copyWith({
    i0.Value<String>? userId,
    i0.Value<String>? barcode,
    i0.Value<String>? id,
    i0.Value<String>? name,
    i0.Value<String?>? brand,
    i0.Value<String>? baseUnit,
    i0.Value<double>? kcalPer100,
    i0.Value<double>? proteinPer100,
    i0.Value<double>? fatPer100,
    i0.Value<double>? carbsPer100,
    i0.Value<double?>? servingSize,
    i0.Value<String>? searchName,
    i0.Value<DateTime>? usedAt,
    i0.Value<bool>? logged,
    i0.Value<int>? rowid,
  }) {
    return i1.OffProductsCompanion(
      userId: userId ?? this.userId,
      barcode: barcode ?? this.barcode,
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      baseUnit: baseUnit ?? this.baseUnit,
      kcalPer100: kcalPer100 ?? this.kcalPer100,
      proteinPer100: proteinPer100 ?? this.proteinPer100,
      fatPer100: fatPer100 ?? this.fatPer100,
      carbsPer100: carbsPer100 ?? this.carbsPer100,
      servingSize: servingSize ?? this.servingSize,
      searchName: searchName ?? this.searchName,
      usedAt: usedAt ?? this.usedAt,
      logged: logged ?? this.logged,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, i0.Expression> toColumns(bool nullToAbsent) {
    final map = <String, i0.Expression>{};
    if (userId.present) {
      map['user_id'] = i0.Variable<String>(userId.value);
    }
    if (barcode.present) {
      map['barcode'] = i0.Variable<String>(barcode.value);
    }
    if (id.present) {
      map['id'] = i0.Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = i0.Variable<String>(name.value);
    }
    if (brand.present) {
      map['brand'] = i0.Variable<String>(brand.value);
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
    if (searchName.present) {
      map['search_name'] = i0.Variable<String>(searchName.value);
    }
    if (usedAt.present) {
      map['used_at'] = i0.Variable<DateTime>(usedAt.value);
    }
    if (logged.present) {
      map['logged'] = i0.Variable<bool>(logged.value);
    }
    if (rowid.present) {
      map['rowid'] = i0.Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OffProductsCompanion(')
          ..write('userId: $userId, ')
          ..write('barcode: $barcode, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('brand: $brand, ')
          ..write('baseUnit: $baseUnit, ')
          ..write('kcalPer100: $kcalPer100, ')
          ..write('proteinPer100: $proteinPer100, ')
          ..write('fatPer100: $fatPer100, ')
          ..write('carbsPer100: $carbsPer100, ')
          ..write('servingSize: $servingSize, ')
          ..write('searchName: $searchName, ')
          ..write('usedAt: $usedAt, ')
          ..write('logged: $logged, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}
