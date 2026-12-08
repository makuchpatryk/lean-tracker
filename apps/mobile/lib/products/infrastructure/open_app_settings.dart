import 'package:app_settings/app_settings.dart';

/// Opens the app's page in the system settings, where the user can allow the camera (BP-001). The only
/// place `app_settings` is used; screens get it through `openSystemSettingsProvider`.
Future<void> openAppSettings() => AppSettings.openAppSettings();
