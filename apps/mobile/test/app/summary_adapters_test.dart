import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/summary_adapters.dart';
import 'package:lean_tracker/diary/diary.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import '../support/diary_samples.dart';
import '../support/fakes.dart';

void main() {
  test(
    'DiaryWeekEntries turns diary entries into intakes of the range',
    () async {
      final repository = FakeEntryRepository();
      await repository.save(
        entryOf(id: 'a', quantity: 150),
      ); // 300 kcal, P 15, F 7.5, C 45
      await repository.save(
        entryOf(id: 'out', date: day.addDays(5), quantity: 100),
      );

      final intakes = await DiaryWeekEntries(
        repository,
      ).watch(day, day.addDays(1)).first;

      expect(intakes, hasLength(1));
      expect(intakes.single.date, day);
      expect(intakes.single.kcal, 300);
      expect(intakes.single.protein, 15);
      expect(intakes.single.fat, 7.5);
      expect(intakes.single.carbs, 45);
    },
  );

  test('weekGoalsOf maps the four goals and passes null through', () {
    final goals = weekGoalsOf(
      const DailyGoals(kcal: 2000, protein: 150, fat: 70, carbs: 240),
    );

    expect(goals?.kcal, 2000);
    expect(goals?.protein, 150);
    expect(goals?.fat, 70);
    expect(goals?.carbs, 240);
    expect(weekGoalsOf(null), isNull);
  });

  test('the range is read for the dates it names only (BR-004)', () async {
    final repository = FakeEntryRepository();
    await repository.save(
      entryOf(id: 'x', date: const LocalDate(2026, 11, 24)),
    );

    final intakes = await DiaryWeekEntries(repository).watch(day, day).first;

    expect(intakes, isEmpty);
  });
}
