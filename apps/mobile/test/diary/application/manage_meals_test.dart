import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/application/manage_meals.dart';
import 'package:lean_tracker/diary/domain/meal.dart';

import '../../support/fakes.dart';

void main() {
  late FakeMealRepository repository;
  late FakeClock clock;
  late FakeMealHistory history;

  setUp(() {
    repository = FakeMealRepository();
    clock = FakeClock();
    history = FakeMealHistory();
  });

  group('AddMeal', () {
    test('adds a custom meal with a uuid at the end of the list', () async {
      final result = await AddMeal(repository, clock, FakeUuid())('  Brunch ');

      expect(result, isA<MealDone>());
      final meals = await repository.meals();
      expect(meals.last.meal, const Meal('id-1'));
      expect(meals.last.name, 'Brunch');
      expect(meals.last.position, 5);
      expect(repository.saves.single.$2, clock.current);
    });

    test('refuses a name that is empty or over 40 characters', () async {
      final add = AddMeal(repository, clock, FakeUuid());

      expect(await add('  '), isA<MealNameRejected>());
      expect(await add('a' * 41), isA<MealNameRejected>());
      expect(repository.saves, isEmpty);
    });

    test('stops at ten meals', () async {
      final add = AddMeal(repository, clock, FakeUuid());
      for (var i = 0; i < 5; i++) {
        expect(await add('Extra $i'), isA<MealDone>());
      }

      expect(await add('One too many'), isA<MealLimitReached>());
      expect((await repository.meals()).length, 10);
    });

    test('a failed write is MealNotSaved', () async {
      repository.failSaves = true;

      expect(
        await AddMeal(repository, clock, FakeUuid())('Brunch'),
        isA<MealNotSaved>(),
      );
    });
  });

  group('RenameMeal', () {
    test('gives a default meal a name of its own', () async {
      final result = await RenameMeal(repository, clock)(
        Meal.lunch,
        ' Lunch at work ',
      );

      expect(result, isA<MealDone>());
      final lunch = (await repository.meals()).firstWhere(
        (m) => m.meal == Meal.lunch,
      );
      expect(lunch.name, 'Lunch at work');
      expect(lunch.position, 2);
    });

    test('writes nothing when the name did not change', () async {
      final rename = RenameMeal(repository, clock);
      await rename(Meal.lunch, 'Same');
      repository.saves.clear();

      expect(await rename(Meal.lunch, 'Same'), isA<MealDone>());
      expect(repository.saves, isEmpty);
    });

    test('refuses a bad name and a meal that is not in the list', () async {
      final rename = RenameMeal(repository, clock);

      expect(await rename(Meal.lunch, ''), isA<MealNameRejected>());
      expect(await rename(const Meal('nope'), 'X'), isA<MealRefused>());
    });
  });

  group('ReorderMeals', () {
    test('writes only the meals that changed place', () async {
      final order = [
        Meal.secondBreakfast,
        Meal.breakfast,
        Meal.lunch,
        Meal.snack,
        Meal.dinner,
      ];

      final result = await ReorderMeals(repository, clock)(order);

      expect(result, isA<MealDone>());
      expect(
        repository.saves.single.$1.map((m) => m.meal),
        unorderedEquals([Meal.breakfast, Meal.secondBreakfast]),
      );
      expect((await repository.meals()).map((m) => m.meal), order);
    });

    test('an unchanged order writes nothing', () async {
      final result = await ReorderMeals(repository, clock)(Meal.defaults);

      expect(result, isA<MealDone>());
      expect(repository.saves, isEmpty);
    });

    test('refuses an order that misses, repeats or invents a meal', () async {
      final reorder = ReorderMeals(repository, clock);

      expect(await reorder([Meal.breakfast]), isA<MealRefused>());
      expect(
        await reorder([...Meal.defaults.take(4), Meal.breakfast]),
        isA<MealRefused>(),
      );
      expect(
        await reorder([...Meal.defaults.take(4), const Meal('nope')]),
        isA<MealRefused>(),
      );
    });
  });

  group('DeleteMeal', () {
    test('deletes a meal and hands its entries to another', () async {
      final result = await DeleteMeal(repository, clock, history)(
        Meal.snack,
        moveTo: Meal.dinner,
      );

      expect(result, isA<MealDone>());
      expect(repository.deleted, [(Meal.snack, Meal.dinner)]);
      expect((await repository.meals()).map((m) => m.meal), [
        Meal.breakfast,
        Meal.secondBreakfast,
        Meal.lunch,
        Meal.dinner,
      ]);
    });

    test('completes the history before it deletes (R10)', () async {
      await DeleteMeal(repository, clock, history)(
        Meal.snack,
        moveTo: Meal.dinner,
      );

      expect(history.calls, 1);
    });

    test(
      'deletes nothing when the history cannot be completed (R10)',
      () async {
        history.complete = false;

        final result = await DeleteMeal(repository, clock, history)(
          Meal.snack,
          moveTo: Meal.dinner,
        );

        expect(result, isA<MealHistoryUnavailable>());
        expect(repository.deleted, isEmpty);
      },
    );

    test('refuses a target that is the meal itself or unknown', () async {
      final delete = DeleteMeal(repository, clock, history);

      expect(await delete(Meal.snack, moveTo: Meal.snack), isA<MealRefused>());
      expect(
        await delete(Meal.snack, moveTo: const Meal('nope')),
        isA<MealRefused>(),
      );
      expect(repository.deleted, isEmpty);
    });

    test('the last meal cannot be deleted', () async {
      final single = FakeMealRepository(
        meals: const [UserMeal(meal: Meal.lunch, position: 0)],
      );

      expect(
        await DeleteMeal(single, clock, history)(
          Meal.lunch,
          moveTo: Meal.dinner,
        ),
        isA<MealRefused>(),
      );
    });
  });
}
