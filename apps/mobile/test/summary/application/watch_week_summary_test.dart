import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/summary/application/week_summary.dart';
import 'package:lean_tracker/summary/domain/week_summary.dart';

import '../../support/fakes.dart';

/// Records the range it was asked for and answers with [entries].
class _FakeWeekEntries implements WeekEntries {
  _FakeWeekEntries(this.entries);

  final List<EntryIntake> entries;
  final ranges = <(LocalDate, LocalDate)>[];

  @override
  Stream<List<EntryIntake>> watch(LocalDate from, LocalDate to) {
    ranges.add((from, to));
    return Stream.value(entries);
  }
}

void main() {
  const goals = WeekGoals(kcal: 2000, protein: 150, fat: 70, carbs: 240);

  test('asks for today and the 6 days before it, from the clock', () async {
    final entries = _FakeWeekEntries(const []);
    final clock = FakeClock(DateTime(2026, 12, 9, 23, 30));

    await WatchWeekSummary(entries, clock)(goals).first;

    expect(entries.ranges.single, (
      const LocalDate(2026, 12, 3),
      const LocalDate(2026, 12, 9),
    ));
  });

  test('moves with the clock, not with a day picked elsewhere', () async {
    final entries = _FakeWeekEntries(const []);
    final clock = FakeClock(DateTime(2026, 12, 9, 12));
    final watch = WatchWeekSummary(entries, clock);

    await watch(goals).first;
    clock.current = DateTime(2026, 12, 12, 12);
    await watch(goals).first;

    expect(entries.ranges.last.$2, const LocalDate(2026, 12, 12));
    expect(entries.ranges.last.$1, const LocalDate(2026, 12, 6));
  });

  test('turns the entries into a summary with the goals', () async {
    final entries = _FakeWeekEntries(const [
      EntryIntake(
        date: LocalDate(2026, 12, 9),
        kcal: 1800,
        protein: 100,
        fat: 50,
        carbs: 200,
      ),
    ]);
    final clock = FakeClock(DateTime(2026, 12, 9, 12));

    final summary = await WatchWeekSummary(entries, clock)(goals).first;

    expect(summary.days.last.kcal, 1800);
    expect(summary.average?.kcal, 1800);
    expect(summary.goals, goals);
  });
}
