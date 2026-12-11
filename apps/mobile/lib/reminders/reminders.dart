/// Public entry of the reminders module: up to three daily local notifications that ask the user to log
/// meals (FR-012). The times live on the phone only. `app/` reaches the module only through this file
/// (ARCHITECTURE: module boundaries).
library;

export 'application/add_reminder.dart';
export 'application/check_reminder_permission.dart';
export 'application/clear_reminders.dart';
export 'application/ports.dart';
export 'application/remove_reminder.dart';
export 'application/reschedule_reminders.dart';
export 'application/watch_reminders.dart';
export 'domain/reminder.dart';
export 'domain/reminder_text.dart';
export 'infrastructure/drift_reminder_store.dart';
export 'infrastructure/local_notifications_scheduler.dart';
export 'infrastructure/open_notification_settings.dart';
export 'infrastructure/reminders_table.dart';
export 'presentation/reminders_providers.dart';
export 'presentation/reminders_section.dart';
