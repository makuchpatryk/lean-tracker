import 'package:drift/drift.dart';

/// Device table of the daily reminder times (FR-012). They stay on this phone and are not synced: a new
/// phone starts without reminders (BR-017). One row per user and time of day; sign-out and account
/// deletion remove the user's rows.
@DataClassName('ReminderRow')
class Reminders extends Table {
  @override
  String get tableName => 'reminders';

  TextColumn get userId => text()();

  /// Minutes since local midnight, 0-1439.
  IntColumn get minutesOfDay => integer()();

  @override
  Set<Column> get primaryKey => {userId, minutesOfDay};
}
