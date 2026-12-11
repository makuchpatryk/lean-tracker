import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/add_reminder.dart';
import '../application/check_reminder_permission.dart';
import '../application/clear_reminders.dart';
import '../application/ports.dart';
import '../application/remove_reminder.dart';
import '../application/reschedule_reminders.dart';
import '../application/watch_reminders.dart';
import '../domain/reminder.dart';
import '../domain/reminder_text.dart';

/// The ports of the reminders, with no adapter of their own: `app/` overrides them with the device store,
/// the local-notification scheduler and the text of the current language (AD9).
final reminderStoreProvider = Provider<ReminderStore>(
  (ref) => throw UnimplementedError(
    'Override reminderStoreProvider in the ProviderScope.',
  ),
);

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => throw UnimplementedError(
    'Override reminderSchedulerProvider in the ProviderScope.',
  ),
);

final reminderTextsProvider = Provider<ReminderTexts>(
  (ref) => throw UnimplementedError(
    'Override reminderTextsProvider in the ProviderScope.',
  ),
);

/// Opens the notification settings of the system (BP-007). Overridden by `app/`.
final openNotificationSettingsProvider = Provider<Future<void> Function()>(
  (ref) => throw UnimplementedError(
    'Override openNotificationSettingsProvider in the ProviderScope.',
  ),
);

final watchRemindersProvider = Provider(
  (ref) => WatchReminders(ref.watch(reminderStoreProvider)),
);

final rescheduleRemindersProvider = Provider(
  (ref) => RescheduleReminders(
    ref.watch(reminderStoreProvider),
    ref.watch(reminderSchedulerProvider),
    ref.watch(reminderTextsProvider),
  ),
);

final addReminderProvider = Provider(
  (ref) => AddReminder(
    ref.watch(reminderStoreProvider),
    ref.watch(reminderSchedulerProvider),
    ref.watch(rescheduleRemindersProvider),
  ),
);

final removeReminderProvider = Provider(
  (ref) => RemoveReminder(
    ref.watch(reminderStoreProvider),
    ref.watch(rescheduleRemindersProvider),
  ),
);

final clearRemindersProvider = Provider(
  (ref) => ClearReminders(
    ref.watch(reminderStoreProvider),
    ref.watch(reminderSchedulerProvider),
  ),
);

/// The reminders of the signed-in user, live. Rebuilt when `app/` changes the store (a new user).
final remindersProvider = StreamProvider<List<Reminder>>(
  (ref) => ref.watch(watchRemindersProvider)(),
);

/// What the system says about notifications now. The screen invalidates it when the app resumes.
final reminderPermissionProvider = FutureProvider<NotificationPermission>(
  (ref) => CheckReminderPermission(ref.watch(reminderSchedulerProvider))(),
);
