import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/infrastructure/drift_off_product_cache.dart';
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart';
import 'package:lean_tracker/products/infrastructure/recents_table.drift.dart';

import '../product_fakes.dart';

Product _off(String barcode, {String name = 'Skyr', String? brand}) =>
    offProduct(name: name, barcode: barcode).copyWith(brand: brand);

void main() {
  late AppDatabase db;
  late DriftOffProductCache cache;
  final t0 = DateTime.utc(2026, 12, 1);
  DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    cache = DriftOffProductCache(db, 'user-a', limit: 3);
  });

  tearDown(() => db.close());

  Future<void> addFavorite(String userId, String barcode) => db
      .into(db.favoriteProducts)
      .insert(
        FavoriteProductsCompanion.insert(
          id: 'fav-$barcode-$userId',
          userId: userId,
          productKey: 'off:$barcode',
          productSnapshot: '{}',
          updatedAt: t0,
        ),
      );

  Future<void> addRecent(String userId, String barcode) => db
      .into(db.recentProducts)
      .insert(
        RecentProductsCompanion.insert(
          userId: userId,
          productKey: 'off:$barcode',
          productSnapshot: '{}',
          lastQuantity: 100,
          lastUnit: 'g',
          lastUsedAt: t0,
        ),
      );

  Future<List<String>> cachedBarcodes(String userId) async {
    final rows = await (db.select(
      db.offProducts,
    )..where((t) => t.userId.equals(userId))).get();
    return rows.map((r) => r.barcode).toList()..sort();
  }

  test('stores what the API returned and finds it by barcode', () async {
    await cache.saveAll([_off('11111111', name: 'Skyr')], now: at(0));

    final found = await cache.byBarcode('11111111');

    expect(found?.name, 'Skyr');
    expect(found?.source, ProductSource.off);
    expect(found?.key, 'off:11111111');
    expect(await cache.byBarcode('99999999'), isNull);
  });

  test(
    'ignores own products: only Open Food Facts products are cached',
    () async {
      await cache.saveAll([ownProduct(barcode: '22222222')], now: at(0));

      expect(await cache.byBarcode('22222222'), isNull);
      expect(await cachedBarcodes('user-a'), isEmpty);
    },
  );

  test('a new answer for a barcode replaces the old values', () async {
    await cache.saveAll([_off('11111111', name: 'Old')], now: at(0));
    await cache.saveAll([
      _off('11111111', name: 'New', brand: 'Piątnica'),
    ], now: at(5));

    final found = await cache.byBarcode('11111111');

    expect(found?.name, 'New');
    expect(found?.brand, 'Piątnica');
    expect(await cachedBarcodes('user-a'), ['11111111']);
  });

  test(
    'search matches name and brand in any case, Polish letters included',
    () async {
      await cache.saveAll([
        _off('11111111', name: 'Ser żółty', brand: 'Łaciate'),
        _off('22222222', name: 'Skyr'),
      ], now: at(0));

      expect((await cache.search('ŻÓŁ')).map((p) => p.barcode), ['11111111']);
      expect((await cache.search('łaC')).map((p) => p.barcode), ['11111111']);
      expect(await cache.search('   '), isEmpty);
    },
  );

  test('search takes % _ and \\ literally', () async {
    await cache.saveAll([
      _off('11111111', name: '100% juice'),
      _off('22222222', name: 'Juice_A'),
      _off('33333333', name: 'Plain'),
    ], now: at(0));

    expect((await cache.search('%')).map((p) => p.barcode), ['11111111']);
    expect((await cache.search('_')).map((p) => p.barcode), ['22222222']);
    expect(await cache.search(r'\'), isEmpty);
    expect((await cache.search('plain')).map((p) => p.barcode), ['33333333']);
  });

  test('search returns at most 30, the most recently used first', () async {
    final big = DriftOffProductCache(db, 'user-a', limit: 100);
    await big.saveAll([
      for (var i = 0; i < 35; i++)
        _off('1000000$i'.padLeft(8, '0'), name: 'Skyr $i'),
    ], now: at(0));
    await big.saveAll([_off('99999999', name: 'Skyr last')], now: at(1));

    final found = await big.search('skyr');

    expect(found, hasLength(30));
    expect(found.first.barcode, '99999999');
  });

  test('over the limit the product used longest ago goes first', () async {
    await cache.saveAll([_off('11111111')], now: at(0));
    await cache.saveAll([_off('22222222')], now: at(1));
    await cache.saveAll([_off('33333333')], now: at(2));
    await cache.saveAll([_off('44444444')], now: at(3));

    expect(await cachedBarcodes('user-a'), [
      '22222222',
      '33333333',
      '44444444',
    ]);
  });

  test('a barcode used again counts as recent and is kept', () async {
    await cache.saveAll([_off('11111111')], now: at(0));
    await cache.saveAll([_off('22222222')], now: at(1));
    await cache.saveAll([_off('33333333')], now: at(2));
    await cache.saveAll([_off('11111111')], now: at(3));
    await cache.saveAll([_off('44444444')], now: at(4));

    expect(await cachedBarcodes('user-a'), [
      '11111111',
      '33333333',
      '44444444',
    ]);
  });

  test('a logged product is never dropped by the limit', () async {
    await cache.markLogged(_off('11111111'), now: at(0));
    await cache.saveAll([_off('22222222')], now: at(1));
    await cache.saveAll([_off('33333333')], now: at(2));
    await cache.saveAll([_off('44444444')], now: at(3));
    await cache.saveAll([_off('55555555')], now: at(4));

    expect(await cachedBarcodes('user-a'), contains('11111111'));
    expect(await cachedBarcodes('user-a'), hasLength(3));
  });

  test('live favorites and recents are never dropped by the limit', () async {
    await cache.saveAll([_off('11111111')], now: at(0));
    await cache.saveAll([_off('22222222')], now: at(1));
    await addFavorite('user-a', '11111111');
    await addRecent('user-a', '22222222');

    await cache.saveAll([_off('33333333')], now: at(2));
    await cache.saveAll([_off('44444444')], now: at(3));
    await cache.saveAll([_off('55555555')], now: at(4));

    expect(
      await cachedBarcodes('user-a'),
      containsAll(['11111111', '22222222']),
    );
  });

  test('a removed favorite does not protect its product', () async {
    await cache.saveAll([_off('11111111')], now: at(0));
    await db
        .into(db.favoriteProducts)
        .insert(
          FavoriteProductsCompanion.insert(
            id: 'fav-gone',
            userId: 'user-a',
            productKey: 'off:11111111',
            productSnapshot: '{}',
            updatedAt: t0,
            deletedAt: Value(t0),
          ),
        );

    await cache.saveAll([_off('22222222')], now: at(1));
    await cache.saveAll([_off('33333333')], now: at(2));
    await cache.saveAll([_off('44444444')], now: at(3));

    expect(await cachedBarcodes('user-a'), isNot(contains('11111111')));
  });

  test('a favorite of another user does not protect the product', () async {
    await cache.saveAll([_off('11111111')], now: at(0));
    await addFavorite('user-b', '11111111');

    await cache.saveAll([_off('22222222')], now: at(1));
    await cache.saveAll([_off('33333333')], now: at(2));
    await cache.saveAll([_off('44444444')], now: at(3));

    expect(await cachedBarcodes('user-a'), isNot(contains('11111111')));
  });

  test('users do not see each other cached products', () async {
    final other = DriftOffProductCache(db, 'user-b', limit: 3);
    await cache.saveAll([_off('11111111', name: 'Skyr mine')], now: at(0));
    await other.saveAll([_off('22222222', name: 'Skyr theirs')], now: at(0));

    expect((await cache.search('skyr')).map((p) => p.name), ['Skyr mine']);
    expect(await other.byBarcode('11111111'), isNull);
  });

  test('clear forgets the user rows and leaves the others', () async {
    final other = DriftOffProductCache(db, 'user-b', limit: 3);
    await cache.saveAll([_off('11111111')], now: at(0));
    await other.saveAll([_off('22222222')], now: at(0));

    await cache.clear();

    expect(await cachedBarcodes('user-a'), isEmpty);
    expect(await cachedBarcodes('user-b'), ['22222222']);
  });
}
