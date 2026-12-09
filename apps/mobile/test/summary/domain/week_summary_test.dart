import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/summary/domain/week_summary.dart';

void main() {
  const today = LocalDate(2026, 12, 9);
  const goals = WeekGoals(kcal: 2000, protein: 150, fat: 70, carbs: 240);

  EntryIntake intake(
    int daysAgo,
    double kcal, {
    double protein = 0,
    double fat = 0,
    double carbs = 0,
  }) => EntryIntake(
    date: today.addDays(-daysAgo),
    kcal: kcal,
    protein: protein,
    fat: fat,
    carbs: carbs,
  );

  WeekSummary summary(List<EntryIntake> entries) =>
      WeekSummary.of(lastDay: today, entries: entries, goals: goals);

  test('covers today and the 6 days before it, oldest first (BR-015)', () {
    final days = summary(const []).days;

    expect(days, hasLength(7));
    expect(days.first.date, const LocalDate(2026, 12, 3));
    expect(days.last.date, today);
  });

  test('the average counts only days with entries (FR-011)', () {
    final result = summary([intake(0, 2000), intake(2, 1800), intake(5, 2200)]);

    expect(result.average?.kcal, 2000);
  });

  test('days without entries are zero bars, not part of the average', () {
    final result = summary([intake(1, 1500)]);

    final empty = result.days.where((d) => !d.hasEntries);
    expect(empty, hasLength(6));
    expect(empty.every((d) => d.kcal == 0), isTrue);
    expect(result.average?.kcal, 1500);
  });

  test('entries of one day add up', () {
    final result = summary([intake(0, 300), intake(0, 450), intake(1, 100)]);

    expect(result.days.last.kcal, 750);
    expect(result.days.last.hasEntries, isTrue);
    expect(result.days[5].kcal, 100);
  });

  test('without entries there is no average (BR-015: shown as a dash)', () {
    expect(summary(const []).average, isNull);
  });

  test('a day that logs 0 kcal still counts as a day with entries', () {
    final result = summary([intake(0, 0), intake(1, 1000)]);

    expect(result.average?.kcal, 500);
  });

  test('the macro averages use the same days', () {
    final result = summary([
      intake(0, 2000, protein: 100, fat: 60, carbs: 200),
      intake(3, 1000, protein: 50, fat: 20, carbs: 100),
    ]);

    expect(result.average?.protein, 75);
    expect(result.average?.fat, 40);
    expect(result.average?.carbs, 150);
  });

  test('entries outside the 7 days are ignored', () {
    final result = summary([intake(7, 5000), intake(-1, 5000), intake(0, 100)]);

    expect(result.average?.kcal, 100);
    expect(result.days.fold(0.0, (sum, d) => sum + d.kcal), 100);
  });

  test('keeps the goals', () {
    expect(summary(const []).goals, goals);
  });

  test('works across a month and year end', () {
    final result = WeekSummary.of(
      lastDay: const LocalDate(2027, 1, 2),
      entries: const [
        EntryIntake(
          date: LocalDate(2026, 12, 31),
          kcal: 900,
          protein: 0,
          fat: 0,
          carbs: 0,
        ),
      ],
      goals: goals,
    );

    expect(result.days.first.date, const LocalDate(2026, 12, 27));
    expect(result.days[4].kcal, 900);
  });
}
