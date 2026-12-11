import '../domain/reminder.dart';
import '../domain/reminder_text.dart';
import 'ports.dart';
import 'reschedule_reminders.dart';

/// Result of adding a reminder.
sealed class AddReminderResult {
  const AddReminderResult();
}

/// The time is saved. [permission] is what the system says after the first-add request: when it is
/// denied the time stays saved and the screen explains how to allow notifications.
final class ReminderAdded extends AddReminderResult {
  const ReminderAdded(this.permission);

  final NotificationPermission permission;
}

final class ReminderLimitReached extends AddReminderResult {
  const ReminderLimitReached();
}

final class ReminderDuplicate extends AddReminderResult {
  const ReminderDuplicate();
}

/// The phone could not write the time; nothing changed.
final class ReminderNotSaved extends AddReminderResult {
  const ReminderNotSaved();
}

/// Adds a daily reminder (FR-012): at most [maxReminders], no repeated time. The first reminder asks
/// the user for the notification permission; a refusal keeps the time (BP-007).
class AddReminder {
  const AddReminder(this._store, this._scheduler, this._reschedule);

  final ReminderStore _store;
  final ReminderScheduler _scheduler;
  final RescheduleReminders _reschedule;

  Future<AddReminderResult> call(Reminder reminder) async {
    switch (judgeAdd(await _store.all(), reminder)) {
      case AddVerdict.limitReached:
        return const ReminderLimitReached();
      case AddVerdict.duplicate:
        return const ReminderDuplicate();
      case AddVerdict.allowed:
        break;
    }
    if (!await _store.add(reminder)) return const ReminderNotSaved();
    var permission = await _scheduler.permission();
    if (permission == NotificationPermission.denied) {
      permission = await _scheduler.requestPermission();
    }
    await _reschedule();
    return ReminderAdded(permission);
  }
}
