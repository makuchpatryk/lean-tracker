import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/domain/day_totals.dart';
import 'package:lean_tracker/diary/domain/meal.dart';

import '../../support/diary_samples.dart';

void main() {
  test(
    '300 + 200 kcal against a 2000 goal: consumed 500, remaining 1500 (FR-003)',
    () {
      final totals = DayTotals.of(
        [
          entryOf(id: 'a', quantity: 150), // 300 kcal
          entryOf(id: 'b', meal: Meal.lunch, quantity: 100), // 200 kcal
        ],
        defaultUserMeals,
        2000,
      );

      expect(totals.total.kcal, 500);
      expect(totals.remainingKcal, 1500);
      expect(totals.perMeal[Meal.breakfast]?.kcal, 300);
      expect(totals.perMeal[Meal.lunch]?.kcal, 200);
    },
  );

  test('a day over the goal has a negative remaining value (FR-003)', () {
    final totals = DayTotals.of(
      [entryOf(quantity: 1500)],
      defaultUserMeals,
      2000,
    ); // 3000 kcal

    expect(totals.remainingKcal, -1000);
  });

  test(
    'an empty day has zeros and every meal of the list (FR-003 edge case)',
    () {
      final totals = DayTotals.of([], defaultUserMeals, 2000);

      expect(totals.total.kcal, 0);
      expect(totals.remainingKcal, 2000);
      expect(totals.perMeal.keys, Meal.defaults);
      expect(totals.perMeal.values.every((n) => n.kcal == 0), isTrue);
    },
  );

  test('macros are summed too', () {
    final totals = DayTotals.of(
      [entryOf(id: 'a'), entryOf(id: 'b', meal: Meal.snack)],
      defaultUserMeals,
      2000,
    );

    expect(totals.total.protein, 20);
    expect(totals.total.carbs, 60);
  });

  test(
    'an entry of a meal the list does not have counts for the first meal',
    () {
      final totals = DayTotals.of(
        [
          entryOf(id: 'a', meal: const Meal('gone'), quantity: 150), // 300 kcal
        ],
        defaultUserMeals,
        2000,
      );

      expect(totals.perMeal[Meal.breakfast]?.kcal, 300);
      expect(totals.perMeal.containsKey(const Meal('gone')), isFalse);
      expect(totals.total.kcal, 300);
    },
  );

  test('custom meals are summed in the order of the list', () {
    const meals = [
      UserMeal(meal: Meal('x'), position: 0, name: 'Early'),
      UserMeal(meal: Meal.lunch, position: 1),
    ];

    final totals = DayTotals.of(
      [
        entryOf(id: 'a', meal: const Meal('x'), quantity: 100),
        entryOf(id: 'b', meal: Meal.lunch, quantity: 50),
      ],
      meals,
      2000,
    );

    expect(totals.perMeal.keys, [const Meal('x'), Meal.lunch]);
    expect(totals.perMeal[const Meal('x')]?.kcal, 200);
    expect(totals.perMeal[Meal.lunch]?.kcal, 100);
  });
}
