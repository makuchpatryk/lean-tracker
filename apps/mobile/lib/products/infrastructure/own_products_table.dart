import 'package:drift/drift.dart';

/// Device table of the user's own products; the columns mirror PRD §13 `products` for own rows (names,
/// `id`, `updated_at` and `deleted_at` for sync). Open Food Facts products are not rows of this table: the
/// device caches them in `off_products` (AD13). Numbers are REAL. The domain validates; there are no CHECK constraints here (the
/// server has its own).
@DataClassName('OwnProductRow')
@TableIndex(name: 'own_products_user_barcode_idx', columns: {#userId, #barcode})
class OwnProducts extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();
  TextColumn get brand => text().nullable()();
  TextColumn get barcode => text().nullable()();
  TextColumn get baseUnit => text()();
  RealColumn get kcalPer100 => real()();
  RealColumn get proteinPer100 => real()();
  RealColumn get fatPer100 => real()();
  RealColumn get carbsPer100 => real()();
  RealColumn get servingSize => real().nullable()();
  BoolColumn get isShared => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// True from the user's change until the server has taken it (FR-013); sync sends these rows.
  BoolColumn get pending => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}
