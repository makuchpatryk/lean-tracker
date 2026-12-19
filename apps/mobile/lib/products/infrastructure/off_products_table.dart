import 'package:drift/drift.dart';

/// Device cache of the Open Food Facts products the API returned for this user's searches and scans
/// (AD13). A cache, not synced data: one row per user and barcode, replaced by the freshest answer,
/// kept offline and when Open Food Facts does not answer. At most 10 000 rows per user: the ones used
/// longest ago go first, except products that were logged and live favorites and recents. Numbers are
/// REAL. The domain validated the values on the server; there are no CHECK constraints here.
@DataClassName('OffProductRow')
@TableIndex(name: 'off_products_used_at_idx', columns: {#userId, #usedAt})
class OffProducts extends Table {
  TextColumn get userId => text()();
  TextColumn get barcode => text()();

  /// The id the API gave the product (derived from the barcode).
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get brand => text().nullable()();
  TextColumn get baseUnit => text()();
  RealColumn get kcalPer100 => real()();
  RealColumn get proteinPer100 => real()();
  RealColumn get fatPer100 => real()();
  RealColumn get carbsPer100 => real()();
  RealColumn get servingSize => real().nullable()();

  /// Lower-cased name and brand, written in Dart: SQLite's LIKE ignores case only for ASCII, so the
  /// offline search matches this column (Polish letters).
  TextColumn get searchName => text()();

  /// When the product was last returned by the API or used; the cache drops the oldest first.
  DateTimeColumn get usedAt => dateTime()();

  /// True once an entry was logged from the product: it never leaves the cache by the limit.
  BoolColumn get logged => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {userId, barcode};
}
