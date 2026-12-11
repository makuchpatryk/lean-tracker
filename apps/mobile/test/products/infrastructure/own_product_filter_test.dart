import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';
import 'package:lean_tracker/products/infrastructure/drift_favorites_recents.dart';
import 'package:lean_tracker/products/infrastructure/drift_local_products.dart';

import '../product_fakes.dart';

// A favorite, recent or search hit of an own product that is deleted on this device is hidden, so an
// entry is never made from a product that is gone everywhere (D-77). Other keys stay.
void main() {
  late AppDatabase db;
  late DriftFavorites favorites;
  late DriftRecents recents;
  late DriftLocalProducts products;
  final t0 = DateTime.utc(2026, 12, 9, 8);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    favorites = DriftFavorites(db, 'user-a');
    recents = DriftRecents(db, 'user-a');
    products = DriftLocalProducts(db, 'user-a');
  });

  tearDown(() => db.close());

  Future<void> markUsed(Product p) =>
      recents.record(p, quantity: 100, unit: RecentUnit.g, now: t0, limit: 20);

  test(
    'a live own product stays in favorites, recents and the search',
    () async {
      final mine = ownProduct(id: 'p1', barcode: '12345678');
      await products.saveOwn(mine);
      await favorites.toggle(mine, id: 'f1', now: t0);
      await markUsed(mine);

      expect(await favorites.watchFavorites().first, hasLength(1));
      expect(await favorites.watchIsFavorite('own:p1').first, isTrue);
      expect(await recents.watchRecents().first, hasLength(1));
      expect(await products.search('skyr'), hasLength(1));
      expect(await products.byBarcode('12345678'), hasLength(1));
    },
  );

  test(
    'a deleted own product disappears from favorites, recents and the search',
    () async {
      final mine = ownProduct(id: 'p1', barcode: '12345678');
      await products.saveOwn(mine);
      await favorites.toggle(mine, id: 'f1', now: t0);
      await markUsed(mine);

      await products.saveOwn(mine.copyWith(deletedAt: t0, updatedAt: t0));

      expect(await favorites.watchFavorites().first, isEmpty);
      expect(await favorites.watchIsFavorite('own:p1').first, isFalse);
      expect(await recents.watchRecents().first, isEmpty);
      expect(await products.search('skyr'), isEmpty);
      expect(await products.byBarcode('12345678'), isEmpty);
    },
  );

  test(
    'an own key without a local row stays visible: a shared product of someone else',
    () async {
      final shared = ownProduct(id: 'theirs', isMine: false, isShared: true);
      await favorites.toggle(shared, id: 'f1', now: t0);
      await markUsed(shared);

      expect(await favorites.watchFavorites().first, hasLength(1));
      expect(await recents.watchRecents().first, hasLength(1));
    },
  );

  test('an Open Food Facts key is never hidden', () async {
    final off = offProduct();
    await favorites.toggle(off, id: 'f1', now: t0);
    await markUsed(off);
    // Even an own product row whose id looks like the barcode does not hide it.
    await products.saveOwn(ownProduct(id: '5901234123457', deletedAt: t0));

    expect(await favorites.watchFavorites().first, hasLength(1));
    expect(await recents.watchRecents().first, hasLength(1));
  });

  test("another user's deleted own product does not hide mine", () async {
    final mine = ownProduct(id: 'p1');
    await favorites.toggle(mine, id: 'f1', now: t0);
    await DriftLocalProducts(
      db,
      'user-b',
    ).saveOwn(mine.copyWith(deletedAt: t0, updatedAt: t0));

    expect(await favorites.watchFavorites().first, hasLength(1));
  });

  test(
    'the favorite shows again when the product is restored by a later edit',
    () async {
      final mine = ownProduct(id: 'p1');
      await products.saveOwn(mine);
      await favorites.toggle(mine, id: 'f1', now: t0);
      await products.saveOwn(mine.copyWith(deletedAt: t0, updatedAt: t0));
      expect(await favorites.watchFavorites().first, isEmpty);

      await products.saveOwn(
        mine.copyWith(updatedAt: t0.add(const Duration(minutes: 1))),
      );

      expect(await favorites.watchFavorites().first, hasLength(1));
    },
  );
}
