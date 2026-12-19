@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/presentation/meals_screen.dart';

import '../../support/diary_harness.dart';
import '../../support/fakes.dart';

const _screen = MealsScreen();

void main() {
  testWidgets('lists the five default meals in order (BR-005)', (tester) async {
    await pumpDiaryScreen(tester, _screen);

    final names = [
      'Breakfast',
      'Second breakfast',
      'Lunch',
      'Afternoon snack',
      'Dinner',
    ];
    for (final name in names) {
      expect(find.text(name), findsOneWidget);
    }
    final tops = [for (final n in names) tester.getTopLeft(find.text(n)).dy];
    expect([...tops]..sort(), tops);
  });

  testWidgets('adds a custom meal at the end', (tester) async {
    final meals = FakeMealRepository();
    await pumpDiaryScreen(tester, _screen, mealRepository: meals);

    await tester.tap(find.text('Add meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Brunch ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Brunch'), findsOneWidget);
    final saved = meals.saves.single.$1.single;
    expect(saved.name, 'Brunch');
    expect(saved.position, 5);
  });

  testWidgets('a name that is empty is refused in the dialog', (tester) async {
    final meals = FakeMealRepository();
    await pumpDiaryScreen(tester, _screen, mealRepository: meals);

    await tester.tap(find.text('Add meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(meals.saves, isEmpty);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('renames a default meal', (tester) async {
    final meals = FakeMealRepository();
    await pumpDiaryScreen(tester, _screen, mealRepository: meals);

    await tester.tap(find.byTooltip('Rename meal').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Porridge');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Porridge'), findsOneWidget);
    expect(find.text('Breakfast'), findsNothing);
    expect(meals.saves.single.$1.single.meal, Meal.breakfast);
  });

  testWidgets('deleting asks where the entries go and moves them', (
    tester,
  ) async {
    final meals = FakeMealRepository();
    await pumpDiaryScreen(tester, _screen, mealRepository: meals);

    await tester.tap(find.byTooltip('Delete meal').first); // Breakfast
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(RadioListTile<Meal>, 'Lunch'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(meals.deleted, [(Meal.breakfast, Meal.lunch)]);
    expect(find.text('Breakfast'), findsNothing);
  });

  testWidgets(
    'a history that cannot be fetched keeps the meal and says why (R10)',
    (tester) async {
      final meals = FakeMealRepository();
      await pumpDiaryScreen(
        tester,
        _screen,
        mealRepository: meals,
        mealHistory: FakeMealHistory(complete: false),
      );

      await tester.tap(find.byTooltip('Delete meal').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(RadioListTile<Meal>, 'Lunch'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(meals.deleted, isEmpty);
      expect(find.text('Breakfast'), findsOneWidget);
      expect(
        find.textContaining('Could not load your whole history'),
        findsOneWidget,
      );
      // The progress dialog is gone.
      expect(find.text('Loading your history…'), findsNothing);
    },
  );

  testWidgets('cancelling the delete dialog changes nothing', (tester) async {
    final meals = FakeMealRepository();
    await pumpDiaryScreen(tester, _screen, mealRepository: meals);

    await tester.tap(find.byTooltip('Delete meal').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(meals.deleted, isEmpty);
    expect(find.text('Breakfast'), findsOneWidget);
  });

  testWidgets('the last meal cannot be deleted', (tester) async {
    final meals = FakeMealRepository(
      meals: const [UserMeal(meal: Meal.lunch, position: 0)],
    );
    await pumpDiaryScreen(tester, _screen, mealRepository: meals);

    final button = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.delete_outline),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('at ten meals adding is off and the limit is said', (
    tester,
  ) async {
    final meals = FakeMealRepository(
      meals: [
        for (var i = 0; i < 10; i++)
          UserMeal(meal: Meal('m$i'), position: i, name: 'Meal $i'),
      ],
    );
    await pumpDiaryScreen(tester, _screen, mealRepository: meals);

    expect(find.text('You can have up to 10 meals.'), findsOneWidget);
  });
}
