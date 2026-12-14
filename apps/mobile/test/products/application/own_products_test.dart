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

/// Records what the products module tells the diary about.
class _Listener implements OwnProductListener {
  final changed = <String>[];
  final deletedIds = <String>[];

  @override
  Future<void> valuesChanged(String productId) async => changed.add(productId);

  @override
  Future<void> deleted(String productId) async => deletedIds.add(productId);
}

void main() {
  late FakeLocalProducts local;
  late FakeClock clock;

  setUp(() {
    local = FakeLocalProducts();
    clock = FakeClock(DateTime.utc(2026, 12, 8, 10));
  });

  CreateOwn create() => CreateOwn(local, clock, FakeUuid());

  group('CreateOwn', () {
    test(
      'saves a private product by default, on the device only (FR-008, BR-009)',
      () async {
        final result = await create()(draft);

        final product = (result as OwnProductSaved).product;
        expect(product.isShared, isFalse);
        expect(product.isMine, isTrue);
        expect(product.id, 'id-1');
        expect(product.updatedAt, DateTime.utc(2026, 12, 8, 10));
        expect(local.own['id-1'], isNotNull);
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

    test('a device write failure is a value', () async {
      local.failSave = true;

      final result = await create()(draft);

      expect(result, isA<OwnProductNotSaved>());
    });
  });

  group('EditOwn', () {
    test('replaces the values and keeps the id', () async {
      local = FakeLocalProducts(
        own: [ownProduct(id: 'p1', name: 'Old')],
      );

      final result = await EditOwn(local, clock)('p1', draft);

      final product = (result! as OwnProductSaved).product;
      expect(product.id, 'p1');
      expect(product.name, 'Skyr');
      expect(local.own['p1']?.name, 'Skyr');
    });

    test('tells the listener when a copied value changed (BR-007)', () async {
      local = FakeLocalProducts(
        own: [ownProduct(id: 'p1', name: 'Old')],
      );
      final listener = _Listener();

      await EditOwn(local, clock, listener)('p1', draft);

      expect(listener.changed, ['p1']);
    });

    test('does not tell the listener when only the sharing changed', () async {
      local = FakeLocalProducts(
        own: [ownProduct(id: 'p1', name: 'Skyr')],
      );
      final listener = _Listener();

      await EditOwn(local, clock, listener)(
        'p1',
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

      expect(listener.changed, isEmpty);
    });

    test('does not tell the listener when the edit is refused', () async {
      local = FakeLocalProducts(own: [ownProduct(id: 'p1')], failSave: true);
      final listener = _Listener();

      await EditOwn(local, clock, listener)('p1', draft);

      expect(listener.changed, isEmpty);
    });

    test('unsharing is stored (BR-009)', () async {
      local = FakeLocalProducts(own: [ownProduct(isShared: true)]);

      await EditOwn(local, clock)('p1', draft);

      expect(local.own['p1']?.isShared, isFalse);
    });

    test('an unknown id returns null', () async {
      expect(await EditOwn(local, clock)('missing', draft), isNull);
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
        await EditOwn(local, clock)('p1', withBarcode('12345678')),
        isA<OwnProductSaved>(),
      );
      expect(
        await EditOwn(local, clock)('p1', withBarcode('87654321')),
        isA<OwnProductInvalid>(),
      );
    });
  });

  group('DeleteOwn', () {
    test('soft-deletes on the device (FR-008)', () async {
      local = FakeLocalProducts(own: [ownProduct(id: 'p1')]);

      final result = await DeleteOwn(local, clock)('p1');

      expect(result, DeleteOwnResult.deleted);
      expect(local.own['p1']?.deletedAt, DateTime.utc(2026, 12, 8, 10));
      expect(await local.findOwn('p1'), isNull);
    });

    test('tells the listener that the product is gone (BR-007)', () async {
      local = FakeLocalProducts(own: [ownProduct(id: 'p1')]);
      final listener = _Listener();

      await DeleteOwn(local, clock, listener)('p1');

      expect(listener.deletedIds, ['p1']);
    });

    test('an unknown product is not found', () async {
      expect(
        await DeleteOwn(local, clock)('missing'),
        DeleteOwnResult.notFound,
      );
    });
  });
}
