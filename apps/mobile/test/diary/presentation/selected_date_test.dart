import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/presentation/diary_providers.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import '../../support/fakes.dart';

void main() {
  late FakeClock clock;
  late ProviderContainer container;

  setUp(() {
    clock = FakeClock(DateTime(2026, 11, 25, 23));
    container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(clock)],
    );
    addTearDown(container.dispose);
  });

  LocalDate shown() => container.read(selectedDateProvider);
  SelectedDate selected() => container.read(selectedDateProvider.notifier);
  void sleepPastMidnight() => clock.current = DateTime(2026, 11, 26, 1);

  test('today moves on to the new day (BR-004)', () {
    shown();
    sleepPastMidnight();
    selected().followToday();

    expect(shown(), const LocalDate(2026, 11, 26));
  });

  test('another day picked by the user stays', () {
    selected().set(const LocalDate(2026, 11, 20));
    sleepPastMidnight();
    selected().followToday();

    expect(shown(), const LocalDate(2026, 11, 20));
  });

  test('going back to today with the arrows counts as today', () {
    selected().previous();
    selected().next();
    sleepPastMidnight();
    selected().followToday();

    expect(shown(), const LocalDate(2026, 11, 26));
  });

  test('a day picked ahead follows the clock once it was today', () {
    selected().next();
    sleepPastMidnight();
    selected().followToday();
    clock.current = DateTime(2026, 11, 27, 1);
    selected().followToday();

    expect(shown(), const LocalDate(2026, 11, 27));
  });
}
