import '../domain/reminder_text.dart';
import 'ports.dart';

/// Brings the system's notifications in line with the stored reminders and the current language and
/// time zone (FR-012). Called after every change, when the signed-in user changes and when the app
/// returns to the foreground, which also covers a permission granted in the system settings and a new
/// time zone.
class RescheduleReminders {
  const RescheduleReminders(this._store, this._scheduler, this._texts);

  final ReminderStore _store;
  final ReminderScheduler _scheduler;
  final ReminderTexts _texts;

  Future<void> call() async {
    if (await _scheduler.permission() == NotificationPermission.granted) {
      await _scheduler.scheduleAll(await _store.all(), _texts.current());
    } else {
      await _scheduler.cancelAll();
    }
  }
}
