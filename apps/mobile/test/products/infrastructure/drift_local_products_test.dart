import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/infrastructure/drift_local_products.dart';
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart';
import 'package:lean_tracker/products/infrastructure/recents_table.drift.dart';
import 'package:lean_tracker/products/infrastructure/product_snapshot_codec.dart';

import '../product_fakes.dart';

void main() {
  late AppDatabase db;
  late DriftLocalProducts repository;
  final at = DateTime.utc(2026, 12, 8);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLocalProducts(db, 'user-a');
  });

  tearDown(() => db.close());

  Future<void> addFavorite(String userId, Product product) => db
      .into(db.favoriteProducts)
      .insert(
        FavoriteProductsCompanion.insert(
          id: 'fav-${product.key}-$userId',
          userId: userId,
          productKey: product.key,
          productSnapshot: encodeSnapshot(product),
          updatedAt: at,
        ),
      );

  Future<void> addRecent(String userId, Product product) => db
      .into(db.recentProducts)
      .insert(
        RecentProductsCompanion.insert(
          userId: userId,
          productKey: product.key,
          productSnapshot: encodeSnapshot(product),
          lastQuantity: 100,
          lastUnit: 'g',
          lastUsedAt: at,
        ),
      );

  test('saves an own product and reads back every field', () async {
    final product = ownProduct(
      barcode: '12345678',
      isShared: true,
    ).copyWith(brand: 'Piątnica', servingSize: 150);

    expect(await repository.saveOwn(product), isA<LocalSaved>());
    final read = await repository.findOwn('p1');

    expect(read?.name, 'Skyr');
    expect(read?.brand, 'Piątnica');
    expect(read?.barcode, '12345678');
    expect(read?.servingSize, 150);
    expect(read?.isShared, isTrue);
    expect(read?.isMine, isTrue);
    expect(read?.updatedAt, product.updatedAt);
  });

  test('saving again replaces the row; a soft delete hides it', () async {
    await repository.saveOwn(ownProduct(name: 'Old'));
    await repository.saveOwn(ownProduct(name: 'New'));
    expect((await repository.findOwn('p1'))?.name, 'New');

    await repository.saveOwn(ownProduct(name: 'New', deletedAt: at));

    expect(await repository.findOwn('p1'), isNull);
    expect(await repository.search('new'), isEmpty);
  });

  test(
    'a favorite own product shows the values of the device, not its snapshot (R3)',
    () async {
      final old = ownProduct(name: 'Old skyr');
      await addFavorite('user-a', old);
      await repository.saveOwn(old.copyWith(name: 'New skyr', kcalPer100: 99));

      final byName = await repository.search('new');
      final byOld = await repository.search('old');

      expect(byName.single.name, 'New skyr');
      expect(byName.single.kcalPer100, 99);
      expect(byName.single.isMine, isTrue);
      expect(byOld, isEmpty);
    },
  );

  test(
    'isDeletedOwn is true only for the user\'s own deleted product',
    () async {
      await repository.saveOwn(ownProduct(id: 'gone', deletedAt: at));
      await repository.saveOwn(ownProduct(id: 'alive'));

      expect(await repository.isDeletedOwn('gone'), isTrue);
      expect(await repository.isDeletedOwn('alive'), isFalse);
      // Another user's shared product is not on this device at all (R1).
      expect(await repository.isDeletedOwn('theirs'), isFalse);
    },
  );

  test(
    'another user\'s products are invisible and cannot be overwritten (BR-001)',
    () async {
      final other = DriftLocalProducts(db, 'user-b');
      await other.saveOwn(ownProduct(name: 'Theirs', barcode: '12345678'));

      expect(await repository.findOwn('p1'), isNull);
      expect(await repository.search('theirs'), isEmpty);
      expect(await repository.ownWithBarcode('12345678'), isEmpty);

      await repository.saveOwn(ownProduct(name: 'Hijack'));

      expect((await other.findOwn('p1'))?.name, 'Theirs');
    },
  );

  test('search is case-insensitive, also for Polish letters', () async {
    await repository.saveOwn(ownProduct(id: 'a', name: 'Żurek'));

    expect((await repository.search('żur')).map((p) => p.name), ['Żurek']);
    expect((await repository.search('ŻUR')).map((p) => p.name), ['Żurek']);
  });

  test(
    'search lists favorites, then recents, then own, each product once (FR-006)',
    () async {
      final favorite = offProduct(name: 'Skyr favorite', barcode: '11111111');
      final recent = offProduct(name: 'Skyr recent', barcode: '22222222');
      await addFavorite('user-a', favorite);
      await addRecent('user-a', recent);
      await addRecent('user-a', favorite); // a favorite that is also recent
      await repository.saveOwn(ownProduct(id: 'mine', name: 'Skyr mine'));

      final names = (await repository.search('sky')).map((p) => p.name);

      expect(names, ['Skyr favorite', 'Skyr recent', 'Skyr mine']);
    },
  );

  test('favorites and recents of another user are not searched', () async {
    await addFavorite('user-b', offProduct(name: 'Skyr secret'));
    await addRecent(
      'user-b',
      offProduct(name: 'Skyr secret 2', barcode: '22222222'),
    );

    expect(await repository.search('sky'), isEmpty);
  });

  test('barcode lookup returns the own product before snapshots', () async {
    await addFavorite('user-a', offProduct(barcode: '12345678'));
    await repository.saveOwn(ownProduct(name: 'Mine', barcode: '12345678'));

    final found = await repository.byBarcode('12345678');

    expect(found.map((p) => p.name), ['Mine', 'Off skyr']);
    expect(found.first.source, ProductSource.own);
  });

  test('a corrupt snapshot is skipped, not thrown', () async {
    await db
        .into(db.favoriteProducts)
        .insert(
          FavoriteProductsCompanion.insert(
            id: 'bad',
            userId: 'user-a',
            productKey: 'off:12345678',
            productSnapshot: 'not json',
            updatedAt: at,
          ),
        );
    await db
        .into(db.favoriteProducts)
        .insert(
          FavoriteProductsCompanion.insert(
            id: 'bad2',
            userId: 'user-a',
            productKey: 'off:87654321',
            productSnapshot: '{"name": 5}',
            updatedAt: at,
          ),
        );

    expect(await repository.search('sk'), isEmpty);
  });

  test(
    'a snapshot keeps a product usable after the source dropped it',
    () async {
      final product = offProduct(name: 'Gone from OFF');
      await addFavorite('user-a', product);

      final found = await repository.search('gone');

      expect(found.single.key, product.key);
      expect(found.single.kcalPer100, 52);
    },
  );

  test('own products come back ordered by name', () async {
    await repository.saveOwn(ownProduct(id: 'b', name: 'Banana'));
    await repository.saveOwn(ownProduct(id: 'a', name: 'Banana bread'));
    await repository.saveOwn(ownProduct(id: 'c', name: 'Apple banana'));

    expect((await repository.search('banana')).map((p) => p.name), [
      'Apple banana',
      'Banana',
      'Banana bread',
    ]);
  });
}
