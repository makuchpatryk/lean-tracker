import '../domain/reminder.dart';
import '../domain/reminder_text.dart';

/// Where the reminder times live: on this phone only, per signed-in user, never synced (FR-012).
/// Declared by the use cases, implemented in `infrastructure`. One instance serves one user.
abstract interface class ReminderStore {
  /// The reminders, earliest first, again after every change.
  Stream<List<Reminder>> watch();

  /// The reminders, earliest first.
  Future<List<Reminder>> all();

  /// Stores a reminder. False when the phone could not write it; nothing changed then.
  Future<bool> add(Reminder reminder);

  /// Removes a reminder. False when the phone could not write; nothing changed then.
  Future<bool> remove(Reminder reminder);

  /// Removes every reminder of the user. False when the phone could not write.
  Future<bool> clear();
}

/// The system side of the reminders: local notifications. Best effort: when the system refuses a
/// request the call returns without effect, because a reminder is a help, not an alarm (FR-012).
abstract interface class ReminderScheduler {
  /// Makes exactly [reminders] the scheduled daily notifications, with [text]. An earlier schedule
  /// that is not in the list is cancelled.
  Future<void> scheduleAll(List<Reminder> reminders, ReminderText text);

  /// Cancels every scheduled reminder.
  Future<void> cancelAll();

  /// What the system says now, without asking the user.
  Future<NotificationPermission> permission();

  /// Asks the user once, where the system supports it. Returns what the system says afterwards.
  Future<NotificationPermission> requestPermission();
}

/// The text of the notification in the current language of the phone, read when scheduling so a change
/// of language shows up after the next [RescheduleReminders].
abstract interface class ReminderTexts {
  ReminderText current();
}
