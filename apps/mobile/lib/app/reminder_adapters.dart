import 'dart:ui';

import '../l10n/app_localizations.dart';
import '../reminders/reminders.dart';

/// The notification text in the language of the phone, read at each schedule (FR-017). The same rule as
/// the app's locale resolution: Polish when the phone is Polish, English otherwise.
class DeviceReminderTexts implements ReminderTexts {
  const DeviceReminderTexts();

  @override
  ReminderText current() {
    final languageCode = PlatformDispatcher.instance.locale.languageCode;
    final l10n = lookupAppLocalizations(
      Locale(languageCode == 'pl' ? 'pl' : 'en'),
    );
    return ReminderText(
      title: l10n.remindersNotificationTitle,
      body: l10n.remindersNotificationBody,
    );
  }
}
