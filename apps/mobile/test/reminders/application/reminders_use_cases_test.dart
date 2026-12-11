import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/reminders/reminders.dart';

import '../support.dart';

const eight = Reminder(8 * 60);
const noon = Reminder(12 * 60);
const evening = Reminder(19 * 60);
const night = Reminder(22 * 60);

void main() {
  group('AddReminder', () {
    test('stores the time and schedules it with the current text', () async {
      final h = RemindersHarness();

      final result = await h.add(eight);

      expect(result, isA<ReminderAdded>());
      expect(h.store.items, [eight]);
      expect(h.scheduler.scheduled, [eight]);
      expect(h.scheduler.scheduledText, h.texts.text);
    });

    test('refuses a fourth reminder and changes nothing (FR-012)', () async {
      final h = RemindersHarness();
      for (final r in [eight, noon, evening]) {
        await h.add(r);
      }

      final result = await h.add(night);

      expect(result, isA<ReminderLimitReached>());
      expect(h.store.items, [eight, noon, evening]);
      expect(h.scheduler.scheduled, [eight, noon, evening]);
    });

    test('refuses a time that is set already', () async {
      final h = RemindersHarness();
      await h.add(eight);

      expect(await h.add(eight), isA<ReminderDuplicate>());
      expect(h.store.items, [eight]);
    });

    test(
      'asks for the permission when it is missing and reports the answer',
      () async {
        final h = RemindersHarness()
          ..scheduler.current = NotificationPermission.denied
          ..scheduler.afterRequest = NotificationPermission.granted;

        final result = await h.add(eight);

        expect(
          (result as ReminderAdded).permission,
          NotificationPermission.granted,
        );
        expect(h.scheduler.requests, 1);
        expect(h.scheduler.scheduled, [eight]);
      },
    );

    test(
      'keeps the time when the permission is refused and schedules nothing (BP-007)',
      () async {
        final h = RemindersHarness()
          ..scheduler.current = NotificationPermission.denied
          ..scheduler.afterRequest = NotificationPermission.denied;

        final result = await h.add(eight);

        expect(
          (result as ReminderAdded).permission,
          NotificationPermission.denied,
        );
        expect(h.store.items, [eight]);
        expect(h.scheduler.scheduled, isEmpty);
      },
    );

    test('does not ask again when the permission is granted', () async {
      final h = RemindersHarness();

      await h.add(eight);

      expect(h.scheduler.requests, 0);
    });

    test('a failed write is ReminderNotSaved and schedules nothing', () async {
      final h = RemindersHarness()..store.failWrites = true;

      expect(await h.add(eight), isA<ReminderNotSaved>());
      expect(h.scheduler.scheduled, isEmpty);
    });
  });

  group('RemoveReminder', () {
    test('removes the time and its notification', () async {
      final h = RemindersHarness();
      await h.add(eight);
      await h.add(noon);

      expect(await h.remove(eight), isTrue);

      expect(h.store.items, [noon]);
      expect(h.scheduler.scheduled, [noon]);
    });

    test('a failed write keeps the reminder and its notification', () async {
      final h = RemindersHarness();
      await h.add(eight);
      h.store.failWrites = true;

      expect(await h.remove(eight), isFalse);
      expect(h.scheduler.scheduled, [eight]);
    });
  });

  group('RescheduleReminders', () {
    test(
      'picks up a permission granted later without a new setup (BP-007)',
      () async {
        final h = RemindersHarness()
          ..scheduler.current = NotificationPermission.denied
          ..scheduler.afterRequest = NotificationPermission.denied;
        await h.add(eight);
        h.scheduler.current = NotificationPermission.granted;

        await h.reschedule();

        expect(h.scheduler.scheduled, [eight]);
      },
    );

    test('uses the text of the language the phone has now', () async {
      final h = RemindersHarness();
      await h.add(eight);
      h.texts.text = const ReminderText(
        title: 'Lean Tracker',
        body: 'Zapisz swoje posiłki',
      );

      await h.reschedule();

      expect(h.scheduler.scheduledText?.body, 'Zapisz swoje posiłki');
    });

    test('cancels everything when the permission is gone', () async {
      final h = RemindersHarness();
      await h.add(eight);
      h.scheduler.current = NotificationPermission.denied;

      await h.reschedule();

      expect(h.scheduler.scheduled, isEmpty);
      expect(h.store.items, [eight]);
    });
  });

  group('ClearReminders', () {
    test('cancels the notifications and deletes the times', () async {
      final h = RemindersHarness();
      await h.add(eight);
      await h.add(noon);

      await h.clear();

      expect(h.scheduler.scheduled, isEmpty);
      expect(h.store.items, isEmpty);
    });
  });

  test('WatchReminders passes the store stream on', () async {
    final h = RemindersHarness();
    await h.add(noon);
    await h.add(eight);

    expect(await WatchReminders(h.store)().first, [eight, noon]);
  });

  test('CheckReminderPermission reads the system without asking', () async {
    final h = RemindersHarness()
      ..scheduler.current = NotificationPermission.denied;

    expect(
      await CheckReminderPermission(h.scheduler)(),
      NotificationPermission.denied,
    );
    expect(h.scheduler.requests, 0);
  });
}
