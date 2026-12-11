import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/reminders/reminders.dart';

void main() {
  test('a reminder splits minutes of the day into hour and minute', () {
    const reminder = Reminder(8 * 60 + 5);

    expect(reminder.hour, 8);
    expect(reminder.minute, 5);
  });

  test('stored minutes outside 0-1439 are not a reminder', () {
    expect(Reminder.tryFromMinutes(-1), isNull);
    expect(Reminder.tryFromMinutes(1440), isNull);
    expect(Reminder.tryFromMinutes(0), const Reminder(0));
    expect(Reminder.tryFromMinutes(1439), const Reminder(1439));
  });

  test('reminders sort earliest first', () {
    final sorted = [
      const Reminder(900),
      const Reminder(60),
      const Reminder(480),
    ]..sort();

    expect(sorted, [
      const Reminder(60),
      const Reminder(480),
      const Reminder(900),
    ]);
  });

  test('a third reminder is allowed, a fourth is refused (FR-012)', () {
    final two = [const Reminder(60), const Reminder(120)];
    final three = [...two, const Reminder(180)];

    expect(judgeAdd(two, const Reminder(240)), AddVerdict.allowed);
    expect(judgeAdd(three, const Reminder(240)), AddVerdict.limitReached);
  });

  test('the same time twice is a duplicate', () {
    expect(
      judgeAdd([const Reminder(480)], const Reminder(480)),
      AddVerdict.duplicate,
    );
  });

  test('the limit wins over the duplicate when both apply', () {
    final three = [
      const Reminder(60),
      const Reminder(120),
      const Reminder(180),
    ];

    expect(judgeAdd(three, const Reminder(60)), AddVerdict.limitReached);
  });
}
