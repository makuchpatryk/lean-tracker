import 'package:drift/drift.dart';

/// Device table of the user's meals (BR-005, FR-013); the columns mirror PRD §13 `meals`. A row is
/// identified by user and id, because every user has the same default ids. A null `name` is a default
/// meal that still has its translated name. A deleted meal stays as a row with `deleted_at` so the
/// deletion syncs.
@DataClassName('MealRow')
class Meals extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text().nullable()();
  IntColumn get position => integer()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// True from the user's change until the server has taken it (FR-013); sync sends these rows.
  BoolColumn get pending => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {userId, id};
}
