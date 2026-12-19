@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/domain/product_snapshot.dart';
import 'package:lean_tracker/diary/domain/units.dart';
import 'package:lean_tracker/diary/presentation/entry_form_screen.dart';

import '../../support/diary_harness.dart';
import '../../support/diary_samples.dart';
import '../../support/fakes.dart';

Future<FakeEntryRepository> pumpCreate(
  WidgetTester tester, {
  FakeEntryRepository? repository,
  bool serving = false,
}) => pumpDiaryScreen(
  tester,
  EntryFormScreen.create(
    snapshot: serving ? servingProduct : plainProduct,
    meal: Meal.lunch,
    date: day,
  ),
  repository: repository,
);

Finder get saveButton => find.widgetWithText(FilledButton, 'Save');

/// The form scrolls, so bring the target into view before tapping it.
Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
}

String get quantityText =>
    (find.byType(TextField).evaluate().single.widget as TextField)
        .controller
        ?.text ??
    '';

void main() {
  recentsAndStarTests();

  testWidgets('an invalid quantity shows the UF-003 error and disables Save', (
    tester,
  ) async {
    await pumpCreate(tester);

    // The range rules themselves are covered in quantity_test.dart; here only the wiring.
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();

    expect(find.text('Enter a quantity from 0.1 to 10000.'), findsOneWidget);
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
  });

  testWidgets('150 g of a 200 kcal product previews 300 kcal (FR-004)', (
    tester,
  ) async {
    await pumpCreate(tester);

    await tester.enterText(find.byType(TextField), '150');
    await tester.pump();

    expect(find.text('300 kcal'), findsOneWidget);
    expect(find.text('Protein 15.0 g'), findsOneWidget);
    expect(find.text('Fat 7.5 g'), findsOneWidget);
    expect(find.text('Carbs 45.0 g'), findsOneWidget);
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNotNull);
  });

  testWidgets('a new entry does not ask for the meal and the date again', (
    tester,
  ) async {
    await pumpCreate(tester);

    expect(find.text('Meal'), findsNothing);
    expect(find.text('Date'), findsNothing);
  });

  testWidgets('a product without a serving size has no serving chip (BR-006)', (
    tester,
  ) async {
    await pumpCreate(tester);

    expect(find.byType(ChoiceChip), findsOneWidget);
    expect(find.textContaining('serving'), findsNothing);
  });

  testWidgets(
    'a product with a serving size offers a serving chip and previews it (BR-006)',
    (tester) async {
      await pumpCreate(tester, serving: true);

      await tapVisible(tester, find.text('serving (30 g)'));
      await tester.enterText(find.byType(TextField), '2');
      await tester.pump();

      expect(
        find.text('60 kcal'),
        findsOneWidget,
      ); // 2 x 30 g at 100 kcal / 100 g
    },
  );

  testWidgets('the − and + buttons step 10 g and clamp at the limits', (
    tester,
  ) async {
    await pumpCreate(tester);

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pump();
    expect(quantityText, '110');

    await tester.tap(find.byTooltip('Decrease quantity'));
    await tester.tap(find.byTooltip('Decrease quantity'));
    await tester.pump();
    expect(quantityText, '90');

    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.byTooltip('Decrease quantity'));
    await tester.pump();
    expect(quantityText, '0.1');
  });

  testWidgets('Save stores the entry with its snapshot and goes back', (
    tester,
  ) async {
    final repository = await pumpCreate(tester);

    await tester.enterText(find.byType(TextField), '150');
    await tester.pump();
    await tapVisible(tester, saveButton);
    await tester.pumpAndSettle();

    final saved = repository.stored.single;
    expect(saved.quantity, 150);
    expect(saved.meal, Meal.lunch);
    expect(saved.entryDate, day);
    expect(saved.snapshot, plainProduct);
    expect(find.byType(EntryFormScreen), findsNothing);
    expect(find.text('base page'), findsOneWidget);
  });

  testWidgets('a failed save shows "Could not save entry." and stays', (
    tester,
  ) async {
    final repository = FakeEntryRepository()..failSaves = true;
    await pumpCreate(tester, repository: repository);

    await tapVisible(tester, saveButton);
    await tester.pumpAndSettle();

    expect(find.text('Could not save entry.'), findsOneWidget);
    expect(find.byType(EntryFormScreen), findsOneWidget);
  });

  group('edit', () {
    late FakeEntryRepository repository;

    setUp(() async {
      repository = FakeEntryRepository();
      await repository.save(
        entryOf(snapshot: servingProduct, quantity: 2, unit: EntryUnit.serving),
      );
    });

    Future<void> pumpEdit(WidgetTester tester) => pumpDiaryScreen(
      tester,
      const EntryFormScreen.edit(entryId: 'e1'),
      repository: repository,
    );

    testWidgets(
      'shows the stored values and saves only quantity and unit (BR-007)',
      (tester) async {
        await pumpEdit(tester);
        expect(quantityText, '2');
        expect(find.text('Served'), findsOneWidget);

        await tester.enterText(find.byType(TextField), '3');
        await tester.pump();
        await tapVisible(tester, saveButton);
        await tester.pumpAndSettle();

        final saved = repository.stored.single;
        expect(saved.quantity, 3);
        expect(saved.meal, Meal.breakfast);
        expect(saved.entryDate, day);
        expect(saved.snapshot, servingProduct);
      },
    );

    testWidgets('the meal and the date are shown but cannot be changed', (
      tester,
    ) async {
      await pumpEdit(tester);

      expect(find.text('Meal'), findsOneWidget);
      expect(find.text('Breakfast'), findsOneWidget);
      expect(find.text('Date'), findsOneWidget);
      expect(find.text('November 25, 2026'), findsOneWidget);
      // Only the unit chips are left: no meal chips and no date button.
      expect(find.byType(ChoiceChip), findsNWidgets(2));
      expect(find.text('Dinner'), findsNothing);
    });

    testWidgets('an entry of an own product can open that product', (
      tester,
    ) async {
      final opened = <String>[];
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.edit(
          entryId: 'e1',
          onEditProduct: (id) async {
            opened.add(id);
            return null;
          },
        ),
        repository: repository,
      );

      await tapVisible(tester, find.text('Edit product'));

      expect(opened, ['ref-1']);
    });

    testWidgets('an entry typed in by hand can change its values', (
      tester,
    ) async {
      final manual = FakeEntryRepository();
      await manual.save(entryOf(id: 'e2'));
      ProductSnapshot? shown;
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.edit(
          entryId: 'e2',
          onEditValues: (current) async {
            shown = current;
            return const ProductSnapshot(
              name: 'Plain',
              baseUnit: BaseUnit.g,
              kcalPer100: 300,
              proteinPer100: 10,
              fatPer100: 5,
              carbsPer100: 30,
              source: EntrySource.manual,
            );
          },
        ),
        repository: manual,
      );

      await tapVisible(tester, find.text('Edit values'));
      await tester.pumpAndSettle();
      expect(shown, plainProduct);
      expect(find.text('300 kcal'), findsOneWidget);

      await tapVisible(tester, saveButton);
      await tester.pumpAndSettle();

      expect(manual.stored.single.snapshot.kcalPer100, 300);
    });

    testWidgets('an entry of an own product has no edit values button', (
      tester,
    ) async {
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.edit(
          entryId: 'e1',
          onEditValues: (current) async => null,
        ),
        repository: repository,
      );

      expect(find.text('Edit values'), findsNothing);
    });

    testWidgets(
      'there is no add-as-product button; that is a checkbox in the values form',
      (tester) async {
        final manual = FakeEntryRepository();
        await manual.save(entryOf(id: 'e2'));
        await pumpDiaryScreen(
          tester,
          EntryFormScreen.edit(entryId: 'e2', onEditValues: (_) async => null),
          repository: manual,
        );

        expect(find.text('Add as product'), findsNothing);
      },
    );

    testWidgets(
      'an entry whose product was deleted is edited like one typed in',
      (tester) async {
        await pumpDiaryScreen(
          tester,
          EntryFormScreen.edit(
            entryId: 'e1',
            onEditProduct: (_) async => null,
            onEditValues: (_) async => null,
            productDeleted: (_) async => true,
          ),
          repository: repository,
        );
        await tester.pumpAndSettle();

        expect(find.text('Edit values'), findsOneWidget);
        expect(find.text('Edit product'), findsNothing);
      },
    );

    testWidgets('an entry whose product still exists keeps its link', (
      tester,
    ) async {
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.edit(
          entryId: 'e1',
          onEditProduct: (_) async => null,
          onEditValues: (_) async => null,
          productDeleted: (_) async => false,
          ownProductExists: (_) async => true,
        ),
        repository: repository,
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit product'), findsOneWidget);
      expect(find.text('Edit values'), findsNothing);
    });

    testWidgets('an entry of another user\'s shared product is left alone (R1)', (
      tester,
    ) async {
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.edit(
          entryId: 'e1',
          onEditProduct: (_) async => null,
          onEditValues: (_) async => null,
          productDeleted: (_) async => false,
          ownProductExists: (_) async => false,
        ),
        repository: repository,
      );
      await tester.pumpAndSettle();

      // Not detached and not editable here: no change of the entry, no product button.
      expect(find.text('Edit product'), findsNothing);
      expect(find.text('Edit values'), findsNothing);
      final stored = await repository.findById('e1');
      expect(stored?.snapshot.source, EntrySource.own);
    });

    testWidgets('an entry typed in by hand has no edit product button', (
      tester,
    ) async {
      final manual = FakeEntryRepository();
      await manual.save(entryOf(id: 'e2'));
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.edit(entryId: 'e2', onEditProduct: (_) async => null),
        repository: manual,
      );

      expect(find.text('Edit product'), findsNothing);
    });

    testWidgets('Cancel in the delete confirmation keeps the entry', (
      tester,
    ) async {
      await pumpEdit(tester);

      await tapVisible(tester, find.text('Delete entry'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this entry?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repository.stored.single.deletedAt, isNull);
      expect(find.byType(EntryFormScreen), findsOneWidget);
    });

    testWidgets('Delete in the confirmation removes the entry and goes back', (
      tester,
    ) async {
      await pumpEdit(tester);

      await tapVisible(tester, find.text('Delete entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(repository.stored.single.deletedAt, isNotNull);
      expect(find.byType(EntryFormScreen), findsNothing);
    });

    testWidgets('a new entry form has no delete button', (tester) async {
      await pumpCreate(tester);

      expect(find.text('Delete entry'), findsNothing);
    });
  });
}

/// BP-003 (a recent opens with its last quantity and unit) and FR-009 (the star slot).
void recentsAndStarTests() {
  group('prefill from a recent (BP-003)', () {
    testWidgets('uses the given quantity and unit', (tester) async {
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.create(
          snapshot: servingProduct,
          meal: Meal.lunch,
          date: day,
          initialQuantity: 2,
          initialUnit: EntryUnit.serving,
        ),
      );

      expect(quantityText, '2');
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(ChoiceChip, 'serving (30 g)'),
            )
            .selected,
        isTrue,
      );
    });

    testWidgets('a unit the product does not offer falls back to its first', (
      tester,
    ) async {
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.create(
          snapshot: plainProduct, // no serving size
          meal: Meal.lunch,
          date: day,
          initialQuantity: 3,
          initialUnit: EntryUnit.serving,
        ),
      );

      expect(quantityText, '3');
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'g'))
            .selected,
        isTrue,
      );
    });

    testWidgets('without a recent the form starts at 100 in the first unit', (
      tester,
    ) async {
      await pumpCreate(tester);

      expect(quantityText, '100');
    });
  });

  group('star slot (FR-009)', () {
    testWidgets('shows the widget the builder returns next to the name', (
      tester,
    ) async {
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.create(
          snapshot: servingProduct,
          meal: Meal.lunch,
          date: day,
          favoriteStar: (snapshot) => Text('star for ${snapshot.name}'),
        ),
      );

      expect(find.text('star for Served'), findsOneWidget);
    });

    testWidgets('shows nothing when the builder returns null', (tester) async {
      await pumpDiaryScreen(
        tester,
        EntryFormScreen.create(
          snapshot: plainProduct,
          meal: Meal.lunch,
          date: day,
          favoriteStar: (_) => null,
        ),
      );

      expect(find.textContaining('star for'), findsNothing);
    });

    testWidgets('the edit form shows the star too', (tester) async {
      final repository = FakeEntryRepository();
      await repository.save(entryOf(snapshot: servingProduct));

      await pumpDiaryScreen(
        tester,
        EntryFormScreen.edit(
          entryId: 'e1',
          favoriteStar: (snapshot) => Text('star for ${snapshot.name}'),
        ),
        repository: repository,
      );

      expect(find.text('star for Served'), findsOneWidget);
    });
  });
}
