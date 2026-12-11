import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../kernel/clock.dart';
import '../application/ports.dart';
import '../domain/reminder.dart';
import '../domain/reminder_text.dart';

/// [ReminderScheduler] over `flutter_local_notifications` (FR-012). The only place the plugin and the
/// time-zone packages are used.
///
/// Each reminder is a daily notification at a wall-clock time (`matchDateTimeComponents: time`), in the
/// zone the phone has when it is scheduled. Android gets the inexact mode, so the app needs no
/// exact-alarm permission: the system may delay a reminder by a few minutes. A reminder owns one of
/// [maxReminders] fixed notification ids, so scheduling again replaces the earlier schedule.
///
/// Best effort: a refusal of the system (a [PlatformException], an unknown zone) ends the call without
/// effect, because a reminder is a help, not an alarm.
class LocalNotificationsScheduler implements ReminderScheduler {
  LocalNotificationsScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    this._clock = const SystemClock(),
    this._localTimezone = _deviceTimezone,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _channelId = 'meal_reminders';
  static const _channelName = 'Meal reminders';
  static const _androidIcon = '@mipmap/ic_launcher';

  final FlutterLocalNotificationsPlugin _plugin;
  final Clock _clock;
  final Future<String> Function() _localTimezone;
  Future<void>? _initialised;

  static Future<String> _deviceTimezone() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  /// Starts the plugin and loads the zone database once. iOS asks for nothing here: the permission is
  /// requested when the user adds the first reminder.
  Future<void> _ensureInitialised() => _initialised ??= () async {
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_androidIcon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }();

  /// Points `tz.local` at the zone the phone has now, so a trip or a changed setting shows up at the
  /// next schedule. An unknown name keeps the earlier zone.
  Future<void> _refreshLocalZone() async {
    try {
      tz.setLocalLocation(tz.getLocation(await _localTimezone()));
    } on Exception {
      // Keep the zone from before; on first use that is UTC, which still fires daily.
    }
  }

  @override
  Future<void> scheduleAll(List<Reminder> reminders, ReminderText text) async {
    try {
      await _ensureInitialised();
      await _refreshLocalZone();
      for (var slot = 0; slot < maxReminders; slot++) {
        final id = slot + 1;
        if (slot < reminders.length) {
          await _schedule(id, reminders[slot], text);
        } else {
          await _plugin.cancel(id: id);
        }
      }
    } on Exception {
      // Best effort, see the class comment.
    }
  }

  Future<void> _schedule(int id, Reminder reminder, ReminderText text) {
    final now = tz.TZDateTime.from(_clock.now(), tz.local);
    var first = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      reminder.hour,
      reminder.minute,
    );
    if (!first.isAfter(now)) {
      first = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        reminder.hour,
        reminder.minute,
      );
    }
    return _plugin.zonedSchedule(
      id: id,
      title: text.title,
      body: text.body,
      scheduledDate: first,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(_channelId, _channelName),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _ensureInitialised();
      await _plugin.cancelAll();
    } on Exception {
      // Best effort, see the class comment.
    }
  }

  @override
  Future<NotificationPermission> permission() async {
    try {
      await _ensureInitialised();
      final enabled = switch (defaultTargetPlatform) {
        TargetPlatform.android =>
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.areNotificationsEnabled(),
        TargetPlatform.iOS =>
          (await _plugin
                  .resolvePlatformSpecificImplementation<
                    IOSFlutterLocalNotificationsPlugin
                  >()
                  ?.checkPermissions())
              ?.isEnabled,
        _ => null,
      };
      return _toPermission(enabled);
    } on Exception {
      return NotificationPermission.denied;
    }
  }

  @override
  Future<NotificationPermission> requestPermission() async {
    try {
      await _ensureInitialised();
      final granted = switch (defaultTargetPlatform) {
        TargetPlatform.android =>
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission(),
        TargetPlatform.iOS =>
          await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true),
        _ => null,
      };
      return _toPermission(granted);
    } on Exception {
      return NotificationPermission.denied;
    }
  }

  static NotificationPermission _toPermission(bool? enabled) => enabled == true
      ? NotificationPermission.granted
      : NotificationPermission.denied;
}
