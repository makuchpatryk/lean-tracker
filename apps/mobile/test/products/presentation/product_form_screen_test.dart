@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/product_values.dart';
import 'package:lean_tracker/products/presentation/barcode_view.dart';
import 'package:lean_tracker/products/presentation/product_form_screen.dart';

import '../product_fakes.dart';
import '../product_harness.dart';

/// The form text fields are found by their label, which AppTextField draws above the field.
Future<void> type(WidgetTester tester, String label, String text) async {
  final labelFinder = find.text(label);
  final fieldFinder = find.descendant(
    of: find.ancestor(of: labelFinder, matching: find.byType(Column)).first,
    matching: find.byType(TextField),
  );
  await tester.enterText(fieldFinder, text);
}

Future<void> fillValid(WidgetTester tester, {String nameLabel = 'Name'}) async {
  await type(tester, nameLabel, 'Skyr');
  await type(tester, 'Energy per 100 (kcal)', '63');
  await type(tester, 'Protein per 100 (g)', '11');
  await type(tester, 'Fat per 100 (g)', '0.2');
  await type(tester, 'Carbohydrates per 100 (g)', '4');
}

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

const entryValues = ProductValues(
  name: 'Unnamed',
  unit: ProductUnit.g,
  kcalPer100: 120,
  proteinPer100: 5,
  fatPer100: 2,
  carbsPer100: 20,
  servingSize: 30,
);

void main() {
  testWidgets(
    'a new product is private until the switch is turned on (FR-008, BR-009)',
    (tester) async {
      final saved = <Product>[];
      final harness = ProductHarness();
      await pumpProductScreen(
        tester,
        ProductFormScreen.create(onValues: (_) {}, onSaved: saved.add),
        harness: harness,
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );

      await fillValid(tester);
      await tapVisible(tester, find.text('Save product'));

      expect(saved.single.name, 'Skyr');
      expect(saved.single.isShared, isFalse);
      expect(harness.local.own[saved.single.id], isNotNull);
    },
  );

  testWidgets('turning the switch on saves a shared product', (tester) async {
    final saved = <Product>[];
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onValues: (_) {}, onSaved: saved.add),
    );

    await fillValid(tester);
    await tapVisible(tester, find.byType(SwitchListTile));
    await tapVisible(tester, find.text('Save product'));

    expect(saved.single.isShared, isTrue);
  });

  testWidgets('invalid fields show their errors and nothing is saved', (
    tester,
  ) async {
    final saved = <Product>[];
    final harness = ProductHarness();
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onValues: (_) {}, onSaved: saved.add),
      harness: harness,
    );

    await type(tester, 'Energy per 100 (kcal)', '10000');
    await tapVisible(tester, find.text('Save product'));

    expect(find.text('Enter a name of 1 to 120 characters.'), findsOneWidget);
    expect(find.text('Enter kcal from 0 to 9999.'), findsOneWidget);
    expect(find.text('Enter a value from 0 to 100.'), findsNWidgets(3));
    expect(saved, isEmpty);
    expect(harness.local.own, isEmpty);
  });

  testWidgets('a scanned barcode is filled in (BR-008)', (tester) async {
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(
        onValues: (_) {},
        onSaved: (_) {},
        initialBarcode: '5901234123457',
      ),
    );

    expect(find.byType(BarcodeView), findsOneWidget);
    expect(find.text('5901234123457'), findsOneWidget);
  });

  testWidgets('the barcode cannot be typed in', (tester) async {
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onValues: (_) {}, onSaved: (_) {}),
    );

    expect(find.byType(BarcodeView), findsNothing);
    expect(find.byTooltip('Scan barcode with the camera'), findsOneWidget);
    // Name, brand and the four values: the barcode is not a text field.
    expect(find.byType(TextField), findsNWidgets(6));
  });

  testWidgets(
    'a barcode the user already has is refused with its own message',
    (tester) async {
      final harness = ProductHarness(
        local: FakeLocalProducts(own: [ownProduct(barcode: '12345678')]),
      );
      await pumpProductScreen(
        tester,
        ProductFormScreen.create(
          onValues: (_) {},
          onSaved: (_) {},
          initialBarcode: '12345678',
        ),
        harness: harness,
      );

      await fillValid(tester);
      await tapVisible(tester, find.text('Save product'));

      expect(
        find.text('You already have a product with this barcode.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a device write failure says so', (tester) async {
    final harness = ProductHarness(local: FakeLocalProducts(failSave: true));
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onValues: (_) {}, onSaved: (_) {}),
      harness: harness,
    );

    await fillValid(tester);
    await tapVisible(tester, find.text('Save product'));

    expect(find.text('Could not save the product.'), findsOneWidget);
  });

  testWidgets(
    'save as a product is on by default and then the name is required',
    (tester) async {
      final saved = <Product>[];
      final values = <ProductValues>[];
      await pumpProductScreen(
        tester,
        ProductFormScreen.create(onSaved: saved.add, onValues: values.add),
      );
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );

      await fillValid(tester);
      await type(tester, 'Name', '');
      await tapVisible(tester, find.text('Save product'));

      expect(find.text('Enter a name of 1 to 120 characters.'), findsOneWidget);
      expect(saved, isEmpty);
      expect(values, isEmpty);
    },
  );

  testWidgets(
    'with save as a product off the values are returned and nothing is stored (BR-008)',
    (tester) async {
      final saved = <Product>[];
      final values = <ProductValues>[];
      final harness = ProductHarness();
      await pumpProductScreen(
        tester,
        ProductFormScreen.create(onSaved: saved.add, onValues: values.add),
        harness: harness,
      );

      await tapVisible(tester, find.byType(CheckboxListTile));
      expect(find.byType(SwitchListTile), findsNothing);
      await fillValid(tester, nameLabel: 'Name (optional)');
      await tapVisible(tester, find.text('Continue'));

      expect(values.single.name, 'Skyr');
      expect(values.single.kcalPer100, 63);
      expect(saved, isEmpty);
      expect(harness.local.own, isEmpty);
    },
  );

  testWidgets('with save as a product off the name may stay empty', (
    tester,
  ) async {
    final values = <ProductValues>[];
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onSaved: (_) {}, onValues: values.add),
    );

    await tapVisible(tester, find.byType(CheckboxListTile));
    await fillValid(tester, nameLabel: 'Name (optional)');
    await type(tester, 'Name (optional)', '');
    await tapVisible(tester, find.text('Continue'));

    expect(values.single.name, 'Unnamed');
  });

  testWidgets('switching save as a product off makes the name optional', (
    tester,
  ) async {
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onSaved: (_) {}, onValues: (_) {}),
    );

    await tapVisible(tester, find.text('Save product'));
    expect(find.text('Enter a name of 1 to 120 characters.'), findsOneWidget);

    await tapVisible(tester, find.byType(CheckboxListTile));

    expect(find.text('Name (optional)'), findsOneWidget);
    expect(find.text('Enter a name of 1 to 120 characters.'), findsNothing);
  });

  testWidgets(
    'the values form of an entry starts with its values and save as a product off',
    (tester) async {
      final values = <ProductValues>[];
      final saved = <Product>[];
      final harness = ProductHarness();
      await pumpProductScreen(
        tester,
        ProductFormScreen.entryValues(
          initialValues: entryValues,
          onValues: values.add,
          onSaved: saved.add,
        ),
        harness: harness,
      );

      expect(find.text('120'), findsOneWidget);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      expect(find.text('Name (optional)'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNothing);

      await type(tester, 'Energy per 100 (kcal)', '150');
      await tapVisible(tester, find.text('Save'));

      expect(values.single.kcalPer100, 150);
      expect(values.single.servingSize, 30);
      expect(saved, isEmpty);
      expect(harness.local.own, isEmpty);
    },
  );

  testWidgets(
    'turning save as a product on in the values form saves a product with a name',
    (tester) async {
      final values = <ProductValues>[];
      final saved = <Product>[];
      final harness = ProductHarness();
      await pumpProductScreen(
        tester,
        ProductFormScreen.entryValues(
          initialValues: entryValues,
          onValues: values.add,
          onSaved: saved.add,
        ),
        harness: harness,
      );

      await tapVisible(tester, find.byType(CheckboxListTile));
      await type(tester, 'Name', '');
      await tapVisible(tester, find.text('Save product'));
      expect(find.text('Enter a name of 1 to 120 characters.'), findsOneWidget);

      await type(tester, 'Name', 'My dish');
      await tapVisible(tester, find.text('Save product'));

      expect(saved.single.name, 'My dish');
      expect(saved.single.kcalPer100, 120);
      expect(harness.local.own[saved.single.id], isNotNull);
      expect(values, isEmpty);
    },
  );

  testWidgets('the form does not ask for a serving size', (tester) async {
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onSaved: (_) {}, onValues: (_) {}),
    );

    expect(find.textContaining('Serving size'), findsNothing);
  });

  testWidgets('the camera button shows the scanned barcode', (tester) async {
    final harness = ProductHarness(
      scanner: fakeScanner(FakeCamera(), const ['5901234123457']),
    );
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onSaved: (_) {}, onValues: (_) {}),
      harness: harness,
    );

    await tapVisible(tester, find.byTooltip('Scan barcode with the camera'));
    await tester.tap(find.text('scan 5901234123457'));
    await tester.pumpAndSettle();

    expect(find.byType(BarcodeView), findsOneWidget);
    expect(find.text('5901234123457'), findsOneWidget);
    expect(find.text('scan 5901234123457'), findsNothing);
  });

  testWidgets('scanning again replaces the barcode', (tester) async {
    final harness = ProductHarness(
      scanner: fakeScanner(FakeCamera(), const ['4006381333931']),
    );
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(
        onSaved: (_) {},
        onValues: (_) {},
        initialBarcode: '5901234123457',
      ),
      harness: harness,
    );

    await tapVisible(tester, find.byTooltip('Scan again'));
    await tester.tap(find.text('scan 4006381333931'));
    await tester.pumpAndSettle();

    expect(find.text('4006381333931'), findsOneWidget);
    expect(find.text('5901234123457'), findsNothing);
  });

  testWidgets(
    'removing the barcode clears it and saves the product without one',
    (tester) async {
      final saved = <Product>[];
      final harness = ProductHarness(
        local: FakeLocalProducts(own: [ownProduct(barcode: '5901234123457')]),
      );
      await pumpProductScreen(
        tester,
        ProductFormScreen.edit(
          product: ownProduct(barcode: '5901234123457'),
          onSaved: saved.add,
          onDeleted: () {},
        ),
        harness: harness,
      );

      await tapVisible(tester, find.byTooltip('Remove barcode'));

      expect(find.byType(BarcodeView), findsNothing);
      expect(find.byTooltip('Scan barcode with the camera'), findsOneWidget);

      await tapVisible(tester, find.text('Save product'));

      expect(saved.single.barcode, isNull);
    },
  );

  testWidgets('editing a product keeps its serving size', (tester) async {
    final saved = <Product>[];
    final harness = ProductHarness(
      local: FakeLocalProducts(own: [ownProduct(servingSize: 30)]),
    );
    await pumpProductScreen(
      tester,
      ProductFormScreen.edit(
        product: ownProduct(servingSize: 30),
        onSaved: saved.add,
        onDeleted: () {},
      ),
      harness: harness,
    );

    await tapVisible(tester, find.text('Save product'));

    expect(saved.single.servingSize, 30);
  });

  testWidgets('editing shows the stored values and saves the change', (
    tester,
  ) async {
    final saved = <Product>[];
    final harness = ProductHarness(
      local: FakeLocalProducts(own: [ownProduct(name: 'Old', isShared: true)]),
    );
    await pumpProductScreen(
      tester,
      ProductFormScreen.edit(
        product: ownProduct(name: 'Old', isShared: true),
        onSaved: saved.add,
        onDeleted: () {},
      ),
      harness: harness,
    );
    expect(find.text('Old'), findsOneWidget);
    expect(find.text('63'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );

    await type(tester, 'Name', 'New');
    await tapVisible(tester, find.byType(SwitchListTile));
    await tapVisible(tester, find.text('Save product'));

    expect(saved.single.name, 'New');
    expect(saved.single.isShared, isFalse);
    expect(harness.local.own['p1']?.name, 'New');
  });

  testWidgets('deleting asks first and then removes the product (FR-008)', (
    tester,
  ) async {
    var deleted = 0;
    final harness = ProductHarness(
      local: FakeLocalProducts(own: [ownProduct()]),
    );
    await pumpProductScreen(
      tester,
      ProductFormScreen.edit(
        product: ownProduct(),
        onSaved: (_) {},
        onDeleted: () => deleted++,
      ),
      harness: harness,
    );

    await tapVisible(tester, find.text('Delete product'));
    expect(
      find.text(
        'Delete this product? Entries you already logged stay as they are.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(deleted, 0);

    await tapVisible(tester, find.text('Delete product'));
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(deleted, 1);
    expect(await harness.local.findOwn('p1'), isNull);
  });

  testWidgets('the edit-by-id screen says so when the product is gone', (
    tester,
  ) async {
    await pumpProductScreen(
      tester,
      EditProductScreen(
        productId: 'missing',
        onSaved: (_) {},
        onDeleted: () {},
      ),
    );

    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
  });

  testWidgets('the edit-by-id screen loads the stored product', (tester) async {
    final harness = ProductHarness(
      local: FakeLocalProducts(own: [ownProduct(name: 'Stored')]),
    );
    await pumpProductScreen(
      tester,
      EditProductScreen(productId: 'p1', onSaved: (_) {}, onDeleted: () {}),
      harness: harness,
    );

    expect(find.text('Stored'), findsOneWidget);
  });
}
