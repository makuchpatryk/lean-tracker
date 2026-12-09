import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/product_adapters.dart';
import 'package:lean_tracker/diary/diary.dart';
import 'package:lean_tracker/products/products.dart';

import '../products/product_fakes.dart';
import '../support/fakes.dart';

void main() {
  group('snapshotOfProduct (BR-007, PRD §13 source_ref)', () {
    test('an own product keeps its id as the reference', () {
      final snapshot = snapshotOfProduct(
        ownProduct(id: 'p1', barcode: '12345678').copyWith(servingSize: 150),
      );

      expect(snapshot.source, EntrySource.own);
      expect(snapshot.sourceRef, 'p1');
      expect(snapshot.name, 'Skyr');
      expect(snapshot.baseUnit, BaseUnit.g);
      expect(snapshot.kcalPer100, 63);
      expect(snapshot.servingSize, 150);
    });

    test('an Open Food Facts product keeps its barcode as the reference', () {
      final snapshot = snapshotOfProduct(offProduct(barcode: '5901234123457'));

      expect(snapshot.source, EntrySource.off);
      expect(snapshot.sourceRef, '5901234123457');
    });

    test('a millilitre product keeps its unit', () {
      final product = Product(
        id: 'p',
        source: ProductSource.own,
        name: 'Juice',
        unit: ProductUnit.ml,
        kcalPer100: 42,
        proteinPer100: 0.5,
        fatPer100: 0.1,
        carbsPer100: 9.8,
        updatedAt: DateTime.utc(2026),
      );

      expect(snapshotOfProduct(product).baseUnit, BaseUnit.ml);
    });
  });

  test('values typed without a product become a manual snapshot (BR-008)', () {
    const values = ProductValues(
      name: 'Soup',
      unit: ProductUnit.ml,
      kcalPer100: 45,
      proteinPer100: 2,
      fatPer100: 1.5,
      carbsPer100: 6,
      servingSize: 250,
    );

    final snapshot = snapshotOfValues(values);

    expect(snapshot.source, EntrySource.manual);
    expect(snapshot.sourceRef, isNull);
    expect(snapshot.baseUnit, BaseUnit.ml);
    expect(snapshot.servingSize, 250);
  });

  group('ProductsEntryCreator', () {
    ProductsEntryCreator creator(FakeLocalProducts local) =>
        ProductsEntryCreator(
          ProductFromEntry(
            CreateOwn(local, FakeProductsApi(), FakeClock(), FakeUuid()),
          ),
        );

    const manual = ProductSnapshot(
      name: 'Soup',
      baseUnit: BaseUnit.ml,
      kcalPer100: 45,
      proteinPer100: 2,
      fatPer100: 1.5,
      carbsPer100: 6,
      source: EntrySource.manual,
    );

    test('saves the entry values as a private own product (UF-005)', () async {
      final local = FakeLocalProducts();

      expect(await creator(local).create(manual), isTrue);

      final saved = local.own.values.single;
      expect(saved.name, 'Soup');
      expect(saved.unit, ProductUnit.ml);
      expect(saved.isShared, isFalse);
    });

    test('says false when the product cannot be saved', () async {
      expect(
        await creator(FakeLocalProducts(failSave: true)).create(manual),
        isFalse,
      );
    });
  });

  group('ProductsUsageRecorder (FR-009)', () {
    late FakeRecentsStore store;
    late ProductsUsageRecorder recorder;

    setUp(() {
      store = FakeRecentsStore();
      recorder = ProductsUsageRecorder(RecordRecent(store, FakeClock()));
    });

    test('an own product comes back with its id and key', () async {
      await recorder.record(
        snapshotOfProduct(ownProduct(id: 'p9').copyWith(servingSize: 150)),
        2,
        EntryUnit.serving,
      );

      final used = store.records.single;
      expect(used.product.key, 'own:p9');
      expect(used.product.id, 'p9');
      expect(used.product.servingSize, 150);
      expect(used.quantity, 2);
      expect(used.unit, RecentUnit.serving);
    });

    test('an Open Food Facts product comes back with its barcode', () async {
      await recorder.record(
        snapshotOfProduct(offProduct(barcode: '5901234123457')),
        80,
        EntryUnit.g,
      );

      final used = store.records.single;
      expect(used.product.key, 'off:5901234123457');
      expect(used.product.barcode, '5901234123457');
      expect(used.unit, RecentUnit.g);
    });

    test('a millilitre unit stays millilitres', () async {
      await recorder.record(
        const ProductSnapshot(
          name: 'Juice',
          baseUnit: BaseUnit.ml,
          kcalPer100: 40,
          proteinPer100: 0,
          fatPer100: 0,
          carbsPer100: 9,
          source: EntrySource.own,
          sourceRef: 'j1',
        ),
        200,
        EntryUnit.ml,
      );

      expect(store.records.single.product.unit, ProductUnit.ml);
      expect(store.records.single.unit, RecentUnit.ml);
    });

    test('a snapshot without a reference is skipped', () async {
      await recorder.record(
        const ProductSnapshot(
          name: 'Soup',
          baseUnit: BaseUnit.g,
          kcalPer100: 1,
          proteinPer100: 0,
          fatPer100: 0,
          carbsPer100: 0,
          source: EntrySource.manual,
        ),
        1,
        EntryUnit.g,
      );

      expect(store.records, isEmpty);
    });
  });
}
