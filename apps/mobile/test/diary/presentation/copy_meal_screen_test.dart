@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/presentation/copy_meal_screen.dart';

import '../../support/diary_harness.dart';
import '../../support/diary_samples.dart';
import '../../support/fakes.dart';

void main() {
  Future<FakeEntryRepository> pump(
    WidgetTester tester, {
    Meal meal = Meal.breakfast,
    FakeEntryRepository? repository,
  }) async {
    final repo = repository ?? FakeEntryRepository();
    if (repository == null) {
      await repo.save(entryOf(id: 'a', quantity: 150)); // 300 kcal
      await repo.save(entryOf(id: 'b', quantity: 50)); // 100 kcal
      await repo.save(entryOf(id: 'c', meal: Meal.dinner));
    }
    await pumpDiaryScreen(
      tester,
      CopyMealScreen(meal: meal, date: day),
      repository: repo,
    );
    return repo;
  }

  testWidgets('names the source and the number of entries on the button', (
    tester,
  ) async {
    await pump(tester);

    expect(find.textContaining('From: Breakfast'), findsOneWidget);
    expect(find.text('Copy 2 entries'), findsOneWidget);
  });

  testWidgets(
    'asks for confirmation with the count and kcal, then copies (BP-004)',
    (tester) async {
      final repo = await pump(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Lunch'));
      await tester.pump();
      await tester.tap(find.text('Copy 2 entries'));
      await tester.pumpAndSettle();

      expect(find.text('Copy to Lunch?'), findsOneWidget);
      expect(
        find.textContaining('2 entries (400 kcal) will be added'),
        findsOneWidget,
      );
      expect(repo.stored, hasLength(3)); // nothing yet

      await tester.tap(find.widgetWithText(TextButton, 'Copy'));
      await tester.pumpAndSettle();

      final lunch = repo.stored.where((e) => e.meal == Meal.lunch).toList();
      expect(lunch, hasLength(2));
      expect(repo.stored.where((e) => e.meal == Meal.breakfast), hasLength(2));
      expect(find.text('base page'), findsOneWidget); // popped back
    },
  );

  testWidgets('cancelling the confirmation copies nothing', (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.text('Copy 2 entries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(repo.stored, hasLength(3));
    expect(find.text('Copy 2 entries'), findsOneWidget);
  });

  testWidgets('a failed copy says so, writes nothing and stays', (
    tester,
  ) async {
    final repo = await pump(tester);
    repo.failSaves = true;

    await tester.tap(find.text('Copy 2 entries'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Copy'));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't copy the meal. Nothing was changed."),
      findsOneWidget,
    );
    expect(repo.stored, hasLength(3));
    expect(find.text('Copy 2 entries'), findsOneWidget);
  });

  testWidgets('the copy button is disabled for an empty meal (BP-004)', (
    tester,
  ) async {
    await pump(tester, meal: Meal.snack);

    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Copy 0 entries'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('a Polish plural is used in the confirmation', (tester) async {
    final repo = FakeEntryRepository();
    for (final id in ['a', 'b', 'c']) {
      await repo.save(entryOf(id: id));
    }
    await pumpDiaryScreen(
      tester,
      CopyMealScreen(meal: Meal.breakfast, date: day),
      repository: repo,
      locale: const Locale('pl'),
    );

    expect(find.text('Kopiuj 3 wpisy'), findsOneWidget);
  });
}
