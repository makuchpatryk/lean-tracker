@Tags(['widget'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/presentation/copy_meal_screen.dart';
import 'package:lean_tracker/diary/presentation/diary_screen.dart';
import 'package:lean_tracker/diary/presentation/entry_form_screen.dart';
import 'package:lean_tracker/diary/presentation/meal_details_screen.dart';

import '../../support/a11y_harness.dart';
import '../../support/diary_harness.dart';
import '../../support/diary_samples.dart';
import '../../support/fakes.dart';

/// A day with entries in two meals, so the screens show cards, rows and totals, not only empty states.
Future<FakeEntryRepository> _filledRepository() async {
  final repository = FakeEntryRepository();
  await repository.save(entryOf(id: 'a', quantity: 150));
  await repository.save(entryOf(id: 'b', snapshot: servingProduct));
  await repository.save(entryOf(id: 'c', meal: Meal.lunch));
  return repository;
}

void main() {
  a11yScreenTests('Diary', (tester, v) async {
    await pumpDiaryScreen(
      tester,
      DiaryScreen(onOpenMeal: (_, _) {}, onAddEntry: (_, _) {}),
      repository: await _filledRepository(),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Meal details', (tester, v) async {
    await pumpDiaryScreen(
      tester,
      MealDetailsScreen(
        meal: Meal.breakfast,
        date: day,
        onAddProduct: () {},
        onOpenEntry: (_) {},
        onCopy: () {},
      ),
      repository: await _filledRepository(),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Meal details (empty)', (tester, v) async {
    await pumpDiaryScreen(
      tester,
      MealDetailsScreen(
        meal: Meal.snack,
        date: day,
        onAddProduct: () {},
        onOpenEntry: (_) {},
        onCopy: () {},
      ),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Quantity (new entry)', (tester, v) async {
    await pumpDiaryScreen(
      tester,
      EntryFormScreen.create(
        snapshot: servingProduct,
        meal: Meal.lunch,
        date: day,
      ),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Quantity (edit entry)', (tester, v) async {
    await pumpDiaryScreen(
      tester,
      const EntryFormScreen.edit(entryId: 'a'),
      repository: await _filledRepository(),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Copy meal', (tester, v) async {
    await pumpDiaryScreen(
      tester,
      CopyMealScreen(meal: Meal.breakfast, date: day),
      repository: await _filledRepository(),
      locale: v.locale,
      textScale: v.textScale,
    );
  });
}
