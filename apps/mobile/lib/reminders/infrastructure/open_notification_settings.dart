import 'package:app_settings/app_settings.dart';

/// Opens the notification settings of the app in the system settings, where the user can allow
/// notifications (BP-007). The only place of this module that uses `app_settings`; the screen gets it
/// through `openNotificationSettingsProvider`.
Future<void> openNotificationSettings() =>
    AppSettings.openAppSettings(type: AppSettingsType.notification);
