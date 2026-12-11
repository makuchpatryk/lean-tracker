import 'package:drift/drift.dart';

import '../application/ports.dart';
import '../domain/reminder.dart';
import 'reminders_table.drift.dart';

/// [ReminderStore] over the device database. One instance serves one user: every query filters by
/// `user_id` (BR-001).
class DriftReminderStore implements ReminderStore {
  DriftReminderStore(this._db, this._userId) : _table = $RemindersTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $RemindersTable _table;

  SimpleSelectStatement<$RemindersTable, ReminderRow> _select() =>
      _db.select(_table)
        ..where((t) => t.userId.equals(_userId))
        ..orderBy([(t) => OrderingTerm.asc(t.minutesOfDay)]);

  /// The stored times as reminders. The database is an untrusted boundary: a value outside 0-1439 is
  /// skipped.
  List<Reminder> _toReminders(List<ReminderRow> rows) => [
    for (final row in rows) ?Reminder.tryFromMinutes(row.minutesOfDay),
  ];

  @override
  Stream<List<Reminder>> watch() => _select().watch().map(_toReminders);

  @override
  Future<List<Reminder>> all() async => _toReminders(await _select().get());

  @override
  Future<bool> add(Reminder reminder) => _write(
    () => _db
        .into(_table)
        .insertOnConflictUpdate(
          RemindersCompanion.insert(
            userId: _userId,
            minutesOfDay: reminder.minutesOfDay,
          ),
        ),
  );

  @override
  Future<bool> remove(Reminder reminder) => _write(
    () =>
        (_db.delete(_table)..where(
              (t) =>
                  t.userId.equals(_userId) &
                  t.minutesOfDay.equals(reminder.minutesOfDay),
            ))
            .go(),
  );

  @override
  Future<bool> clear() => _write(
    () => (_db.delete(_table)..where((t) => t.userId.equals(_userId))).go(),
  );

  /// Runs a write; Drift and SQLite errors never cross outward (AD5).
  Future<bool> _write(Future<Object?> Function() write) async {
    try {
      await write();
      return true;
    } on Exception {
      return false;
    }
  }
}
