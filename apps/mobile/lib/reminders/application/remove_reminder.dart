import '../domain/reminder.dart';
import 'ports.dart';
import 'reschedule_reminders.dart';

/// Removes a daily reminder and its notification (FR-012).
class RemoveReminder {
  const RemoveReminder(this._store, this._reschedule);

  final ReminderStore _store;
  final RescheduleReminders _reschedule;

  /// False when the phone could not write; the reminder stays.
  Future<bool> call(Reminder reminder) async {
    if (!await _store.remove(reminder)) return false;
    await _reschedule();
    return true;
  }
}
