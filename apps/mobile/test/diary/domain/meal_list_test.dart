import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/domain/meal_list.dart';

void main() {
  group('resolveMeal', () {
    test('keeps a meal the list has', () {
      expect(resolveMeal(Meal.lunch, defaultUserMeals), Meal.lunch);
    });

    test('falls back to the first meal of the list for an unknown one', () {
      expect(resolveMeal(const Meal('gone'), defaultUserMeals), Meal.breakfast);
    });

    test('keeps the meal when there is no list yet', () {
      expect(resolveMeal(Meal.dinner, const []), Meal.dinner);
    });
  });

  group('Meal.tryParse', () {
    test('accepts an id of 1 to 64 characters', () {
      expect(Meal.tryParse('a'), const Meal('a'));
      expect(Meal.tryParse('ż' * 64), Meal('ż' * 64));
    });

    test('refuses an empty id and one over 64 characters', () {
      expect(Meal.tryParse(''), isNull);
      expect(Meal.tryParse('ż' * 65), isNull);
    });
  });

  group('cleanMealName', () {
    test('trims the name', () {
      expect(cleanMealName('  Brunch  '), 'Brunch');
    });

    test('refuses an empty or blank name', () {
      expect(cleanMealName(''), isNull);
      expect(cleanMealName('   '), isNull);
    });

    test(
      'accepts 40 characters and refuses 41 (counting letters, not bytes)',
      () {
        expect(cleanMealName('ż' * 40), 'ż' * 40);
        expect(cleanMealName('ż' * 41), isNull);
      },
    );
  });

  test('the five default meals are in the order the Diary shows (BR-005)', () {
    expect(defaultUserMeals.map((m) => m.meal), Meal.defaults);
    expect(defaultUserMeals.map((m) => m.position), [0, 1, 2, 3, 4]);
    expect(defaultUserMeals.every((m) => m.name == null), isTrue);
  });
}
