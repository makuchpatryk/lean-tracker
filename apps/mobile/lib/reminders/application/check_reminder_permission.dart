import '../domain/reminder_text.dart';
import 'ports.dart';

/// Whether the system lets the app show notifications now, for the message on the reminders screen
/// (BP-007). It never asks the user.
class CheckReminderPermission {
  const CheckReminderPermission(this._scheduler);

  final ReminderScheduler _scheduler;

  Future<NotificationPermission> call() => _scheduler.permission();
}
