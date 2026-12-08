import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/own_products.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/product_values.dart';

import '../../support/fakes.dart';
import '../product_fakes.dart';

const draft = ProductDraft(
  name: 'Skyr',
  unit: ProductUnit.g,
  kcal: '63',
  protein: '11',
  fat: '0.2',
  carbs: '4',
);

void main() {
  late FakeLocalProducts local;
  late FakeProductsApi api;
  late FakeClock clock;

  setUp(() {
    local = FakeLocalProducts();
    api = FakeProductsApi();
    clock = FakeClock(DateTime.utc(2026, 12, 8, 10));
  });

  CreateOwn create() => CreateOwn(local, api, clock, FakeUuid());

  group('CreateOwn', () {
    test(
      'saves a private product by default and tells the API (FR-008, BR-009)',
      () async {
        final result = await create()(draft);

        final product = (result as OwnProductSaved).product;
        expect(product.isShared, isFalse);
        expect(product.isMine, isTrue);
        expect(product.id, 'id-1');
        expect(product.updatedAt, DateTime.utc(2026, 12, 8, 10));
        expect(local.own['id-1'], isNotNull);
        expect(api.pushed.single.id, 'id-1');
      },
    );

    test('keeps the sharing switch', () async {
      final result = await create()(
        const ProductDraft(
          name: 'Skyr',
          unit: ProductUnit.g,
          kcal: '63',
          protein: '11',
          fat: '0.2',
          carbs: '4',
          isShared: true,
        ),
      );

      expect((result as OwnProductSaved).product.isShared, isTrue);
    });

    test('invalid fields are reported and nothing is stored', () async {
      final result = await create()(
        const ProductDraft(
          name: '',
          unit: ProductUnit.g,
          kcal: '10000',
          protein: '1',
          fat: '1',
          carbs: '1',
        ),
      );

      expect((result as OwnProductInvalid).errors.keys, {
        ProductField.name,
        ProductField.kcal,
      });
      expect(local.own, isEmpty);
      expect(api.pushed, isEmpty);
    });

    test('a second product with the same barcode is refused (D-68)', () async {
      local = FakeLocalProducts(own: [ownProduct(barcode: '12345678')]);
      final result = await create()(
        const ProductDraft(
          name: 'Other',
          unit: ProductUnit.g,
          kcal: '1',
          protein: '1',
          fat: '1',
          carbs: '1',
          barcode: '12345678',
        ),
      );

      expect((result as OwnProductInvalid).errors, {
        ProductField.barcode: ProductError.duplicateBarcode,
      });
    });

    test(
      'a device write failure is a value, and the API is not told',
      () async {
        local.failSave = true;

        final result = await create()(draft);

        expect(result, isA<OwnProductNotSaved>());
        expect(api.pushed, isEmpty);
      },
    );
  });

  group('EditOwn', () {
    test('replaces the values and keeps the id', () async {
      local = FakeLocalProducts(
        own: [ownProduct(id: 'p1', name: 'Old')],
      );

      final result = await EditOwn(local, api, clock)('p1', draft);

      final product = (result! as OwnProductSaved).product;
      expect(product.id, 'p1');
      expect(product.name, 'Skyr');
      expect(local.own['p1']?.name, 'Skyr');
      expect(api.pushed.single.name, 'Skyr');
    });

    test('unsharing is stored (BR-009)', () async {
      local = FakeLocalProducts(own: [ownProduct(isShared: true)]);

      await EditOwn(local, api, clock)('p1', draft);

      expect(local.own['p1']?.isShared, isFalse);
    });

    test('an unknown id returns null', () async {
      expect(await EditOwn(local, api, clock)('missing', draft), isNull);
    });

    test('its own barcode is not a duplicate, another product\'s is', () async {
      local = FakeLocalProducts(
        own: [
          ownProduct(id: 'p1', barcode: '12345678'),
          ownProduct(id: 'p2', barcode: '87654321'),
        ],
      );
      ProductDraft withBarcode(String barcode) => ProductDraft(
        name: 'Skyr',
        unit: ProductUnit.g,
        kcal: '1',
        protein: '1',
        fat: '1',
        carbs: '1',
        barcode: barcode,
      );

      expect(
        await EditOwn(local, api, clock)('p1', withBarcode('12345678')),
        isA<OwnProductSaved>(),
      );
      expect(
        await EditOwn(local, api, clock)('p1', withBarcode('87654321')),
        isA<OwnProductInvalid>(),
      );
    });
  });

  group('DeleteOwn', () {
    test('soft-deletes and tells the API (FR-008)', () async {
      local = FakeLocalProducts(own: [ownProduct(id: 'p1')]);

      final result = await DeleteOwn(local, api, clock)('p1');

      expect(result, DeleteOwnResult.deleted);
      expect(local.own['p1']?.deletedAt, DateTime.utc(2026, 12, 8, 10));
      expect(await local.findOwn('p1'), isNull);
      expect(api.deleted, ['p1']);
    });

    test('an unknown product is not found', () async {
      expect(
        await DeleteOwn(local, api, clock)('missing'),
        DeleteOwnResult.notFound,
      );
      expect(api.deleted, isEmpty);
    });
  });

  group('a slow network never delays a save (AD4, BR-014)', () {
    late Completer<void> pending;

    setUp(() {
      pending = Completer<void>();
      api.hold = pending;
      addTearDown(() {
        if (!pending.isCompleted) pending.complete();
      });
    });

    test('CreateOwn returns while the push is pending', () async {
      final result = await create()(draft);

      expect(result, isA<OwnProductSaved>());
      expect(api.pushed.single.id, 'id-1');
    });

    test('EditOwn returns while the push is pending', () async {
      local = FakeLocalProducts(
        own: [ownProduct(id: 'p1', name: 'Old')],
      );

      final result = await EditOwn(local, api, clock)('p1', draft);

      expect(result, isA<OwnProductSaved>());
      expect(api.pushed.single.name, 'Skyr');
    });

    test('DeleteOwn returns while the delete is pending', () async {
      local = FakeLocalProducts(own: [ownProduct(id: 'p1')]);

      final result = await DeleteOwn(local, api, clock)('p1');

      expect(result, DeleteOwnResult.deleted);
      expect(api.deleted, ['p1']);
    });
  });

  group('ProductFromEntry', () {
    test(
      'creates a private own product from the entry values (BR-007)',
      () async {
        final result = await ProductFromEntry(create())(
          name: 'Soup',
          unit: ProductUnit.ml,
          kcalPer100: 45,
          proteinPer100: 2,
          fatPer100: 1.5,
          carbsPer100: 6,
          servingSize: 250,
        );

        final product = (result as OwnProductSaved).product;
        expect(product.isShared, isFalse);
        expect(product.unit, ProductUnit.ml);
        expect(product.kcalPer100, 45);
        expect(product.servingSize, 250);
        expect(product.barcode, isNull);
      },
    );

    test('values outside the limits come back as invalid', () async {
      final result = await ProductFromEntry(create())(
        name: 'Soup',
        unit: ProductUnit.g,
        kcalPer100: 20000,
        proteinPer100: 0,
        fatPer100: 0,
        carbsPer100: 0,
      );

      expect((result as OwnProductInvalid).errors.keys, {ProductField.kcal});
    });
  });
}
