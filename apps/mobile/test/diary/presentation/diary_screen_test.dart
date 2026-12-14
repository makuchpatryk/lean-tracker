@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/application/day_history.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/domain/units.dart';
import 'package:lean_tracker/diary/presentation/diary_screen.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import '../../support/diary_harness.dart';
import '../../support/diary_samples.dart';
import '../../support/fakes.dart';

const screen = DiaryScreen(onOpenMeal: _noop, onAddEntry: _noop);

void _noop(Meal meal, LocalDate date) {}

Future<FakeEntryRepository> pumpScreen(
  WidgetTester tester, {
  FakeEntryRepository? repository,
  Locale locale = const Locale('en'),
  double textScale = 1,
  FakeDayHistory? dayHistory,
}) => pumpDiaryScreen(
  tester,
  screen,
  repository: repository,
  dayHistory: dayHistory,
  locale: locale,
  textScale: textScale,
);

void main() {
  testWidgets(
    '300 + 200 kcal against 2000 shows consumed 500 and remaining 1500 (FR-003)',
    (tester) async {
      final repository = FakeEntryRepository();
      await repository.save(entryOf(id: 'a', quantity: 150)); // 300 kcal
      await repository.save(entryOf(id: 'b', meal: Meal.lunch)); // 200 kcal

      await pumpScreen(tester, repository: repository);

      expect(find.text('1,500'), findsOneWidget);
      expect(find.text('kcal left'), findsOneWidget);
      expect(find.text('Eaten 500 of 2,000 kcal'), findsOneWidget);
    },
  );

  testWidgets(
    'a day over the goal shows remaining with a minus sign (FR-003)',
    (tester) async {
      final repository = FakeEntryRepository();
      await repository.save(entryOf(quantity: 1500)); // 3000 kcal

      await pumpScreen(tester, repository: repository);

      expect(find.text('−1,000'), findsOneWidget);
    },
  );

  testWidgets('macros show consumed over goal', (tester) async {
    final repository = FakeEntryRepository();
    await repository.save(entryOf(quantity: 150)); // P 15, F 7.5, C 45

    await pumpScreen(tester, repository: repository);

    expect(find.text('Protein 15 / 150 g'), findsOneWidget);
    expect(find.text('Fat 8 / 70 g'), findsOneWidget);
    expect(find.text('Carbs 45 / 240 g'), findsOneWidget);
  });

  testWidgets(
    'an empty day shows zeros, five empty meals and a plus for each (UF-002)',
    (tester) async {
      await pumpScreen(tester);

      expect(find.text('2,000'), findsOneWidget);
      expect(find.text('No entries'), findsNWidgets(5));
      for (final meal in [
        'Breakfast',
        'Second breakfast',
        'Lunch',
        'Afternoon snack',
        'Dinner',
      ]) {
        expect(find.text(meal), findsOneWidget);
        expect(find.byTooltip('Add entry to $meal'), findsOneWidget);
      }
    },
  );

  testWidgets('a meal card shows its kcal, entry count and names', (
    tester,
  ) async {
    final repository = FakeEntryRepository();
    await repository.save(entryOf(id: 'a', quantity: 150)); // Plain, 300 kcal
    await repository.save(
      entryOf(
        id: 'b',
        snapshot: juiceProduct,
        unit: EntryUnit.ml,
        quantity: 250,
      ),
    ); // Juice, 100 kcal

    await pumpScreen(tester, repository: repository);

    expect(find.text('400 kcal · 2 entries'), findsOneWidget);
    expect(find.text('Plain, Juice'), findsOneWidget);
  });

  testWidgets('the arrows change the day and its entries (UF-002)', (
    tester,
  ) async {
    final repository = FakeEntryRepository();
    await repository.save(entryOf(id: 'next', date: day.addDays(1)));
    await pumpScreen(tester, repository: repository);
    expect(find.text('Wednesday, November 25'), findsOneWidget);
    expect(find.text('No entries'), findsNWidgets(5));

    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();

    expect(find.text('Thursday, November 26'), findsOneWidget);
    expect(find.text('No entries'), findsNWidgets(4));

    await tester.tap(find.byTooltip('Previous day'));
    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();

    expect(find.text('Tuesday, November 24'), findsOneWidget);
  });

  testWidgets('the plus button and the card report the meal and the date', (
    tester,
  ) async {
    final opened = <(Meal, LocalDate)>[];
    final added = <(Meal, LocalDate)>[];
    await pumpDiaryScreen(
      tester,
      DiaryScreen(
        onOpenMeal: (meal, date) => opened.add((meal, date)),
        onAddEntry: (meal, date) => added.add((meal, date)),
      ),
    );

    await tester.tap(find.byTooltip('Add entry to Dinner'));
    await tester.tap(find.text('Lunch'));

    expect(added, [(Meal.dinner, day)]);
    expect(opened, [(Meal.lunch, day)]);
  });

  testWidgets('360 dp wide at 200 % text causes no overflow', (tester) async {
    final repository = FakeEntryRepository();
    for (final meal in Meal.defaults) {
      await repository.save(entryOf(id: meal.id, meal: meal, quantity: 900));
    }

    await pumpScreen(tester, repository: repository, textScale: 2);

    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Polish texts, date and plurals (FR-017)', (tester) async {
    final repository = FakeEntryRepository();
    await repository.save(entryOf(id: 'a'));
    await repository.save(entryOf(id: 'b'));
    await repository.save(entryOf(id: 'c', meal: Meal.lunch));

    await pumpScreen(
      tester,
      repository: repository,
      locale: const Locale('pl'),
    );

    expect(find.text('Środa, 25 listopada'), findsOneWidget);
    expect(find.text('kcal zostało'), findsOneWidget);
    expect(find.text('Śniadanie'), findsOneWidget);
    expect(find.text('400 kcal · 2 wpisy'), findsOneWidget);
    expect(find.text('200 kcal · 1 wpis'), findsOneWidget);
    expect(find.text('Brak wpisów'), findsNWidgets(3));
  });

  offlineDayTests();
}

void offlineDayTests() {
  testWidgets(
    'a day that is not on the device shows the offline message and no sums (FR-013)',
    (tester) async {
      final repository = FakeEntryRepository();
      // One entry of that day happens to be here (a pull brought it), but the day is not complete.
      await repository.save(entryOf(id: 'a', quantity: 150)); // 300 kcal

      await pumpScreen(
        tester,
        repository: repository,
        dayHistory: FakeDayHistory(DayHistoryStatus.offlineMissing),
      );

      expect(
        find.text('No connection — this day is not on the device yet'),
        findsOneWidget,
      );
      expect(find.text('kcal left'), findsNothing);
      expect(find.textContaining('Eaten'), findsNothing);
    },
  );

  testWidgets('the offline message is in Polish for a Polish phone', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      locale: const Locale('pl'),
      dayHistory: FakeDayHistory(DayHistoryStatus.offlineMissing),
    );

    expect(
      find.text('Brak połączenia — ten dzień nie jest jeszcze na urządzeniu'),
      findsOneWidget,
    );
  });

  testWidgets('retry asks for the day again and shows it when it is there', (
    tester,
  ) async {
    final history = FakeDayHistory(DayHistoryStatus.offlineMissing);
    await pumpScreen(tester, dayHistory: history);
    final asked = history.asked.length;

    history.status = DayHistoryStatus.available;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(history.asked.length, greaterThan(asked));
    expect(
      find.text('No connection — this day is not on the device yet'),
      findsNothing,
    );
    expect(find.text('kcal left'), findsOneWidget);
  });

  testWidgets('a day that is on the device is shown without a message', (
    tester,
  ) async {
    await pumpScreen(tester, dayHistory: FakeDayHistory());

    expect(
      find.text('No connection — this day is not on the device yet'),
      findsNothing,
    );
  });

  testWidgets(
    'the Diary draws the meals of the list: a custom name, the order, the entries of a removed meal under the first (BR-005)',
    (tester) async {
      final repository = FakeEntryRepository();
      await repository.save(entryOf(id: 'a', meal: const Meal('brunch')));
      await repository.save(entryOf(id: 'b', meal: const Meal('gone')));
      final meals = FakeMealRepository(
        meals: const [
          UserMeal(meal: Meal('brunch'), position: 0, name: 'Brunch'),
          UserMeal(meal: Meal.dinner, position: 1, name: 'Supper'),
        ],
      );

      await pumpDiaryScreen(
        tester,
        screen,
        repository: repository,
        mealRepository: meals,
      );

      expect(find.text('Brunch'), findsOneWidget);
      expect(find.text('Supper'), findsOneWidget);
      expect(find.text('Breakfast'), findsNothing);
      expect(find.text('Lunch'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Brunch')).dy,
        lessThan(tester.getTopLeft(find.text('Supper')).dy),
      );
      // Both entries are counted under the first meal; the second meal stays empty.
      expect(find.text('No entries'), findsOneWidget);
      expect(find.text('400 kcal · 2 entries'), findsOneWidget);
    },
  );

  testWidgets('a renamed default meal keeps its name after a language change', (
    tester,
  ) async {
    final meals = FakeMealRepository(
      meals: const [
        UserMeal(meal: Meal.breakfast, position: 0, name: 'Porridge'),
        UserMeal(meal: Meal.lunch, position: 1),
      ],
    );

    await pumpDiaryScreen(
      tester,
      screen,
      mealRepository: meals,
      locale: const Locale('pl'),
    );

    expect(find.text('Porridge'), findsOneWidget);
    expect(find.text('Obiad'), findsOneWidget);
  });
}
