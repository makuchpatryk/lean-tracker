import 'package:drift/drift.dart';

/// Device table of the user's goals, the source of truth on the phone (BR-014, FR-013). Named like the
/// server table `user_settings`. A change is saved here with its `updated_at` and `pending`, and sync
/// carries it to the server and back like every other collection.
@DataClassName('LocalGoalsRow')
class LocalGoals extends Table {
  @override
  String get tableName => 'user_settings';

  TextColumn get userId => text()();
  IntColumn get goalKcal => integer()();
  IntColumn get goalProteinG => integer()();
  IntColumn get goalFatG => integer()();
  IntColumn get goalCarbsG => integer()();

  /// The moment of the user's last change; the later one wins a conflict. The default is the epoch, for
  /// the goals that were cached before M6 and have no timestamp.
  DateTimeColumn get updatedAt =>
      dateTime().withDefault(Constant(DateTime.utc(1970)))();

  /// True from the user's change until the server has taken it.
  BoolColumn get pending => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {userId};
}
