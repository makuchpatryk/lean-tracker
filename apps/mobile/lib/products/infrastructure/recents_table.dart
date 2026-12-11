import 'package:drift/drift.dart';

/// Device table of recently used products (PRD §13 `recents`): one row per user and product key, with
/// a snapshot like favorites and the last quantity and unit used.
@DataClassName('RecentRow')
class RecentProducts extends Table {
  @override
  String get tableName => 'recents';

  TextColumn get userId => text()();
  TextColumn get productKey => text()();
  TextColumn get productSnapshot => text()();
  RealColumn get lastQuantity => real()();
  TextColumn get lastUnit => text()();
  DateTimeColumn get lastUsedAt => dateTime()();

  /// True from the user's change until the server has taken it (FR-013); sync sends these rows.
  BoolColumn get pending => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {userId, productKey};
}
