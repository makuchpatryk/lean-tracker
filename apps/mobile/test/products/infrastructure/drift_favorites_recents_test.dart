import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';
import 'package:lean_tracker/products/infrastructure/drift_favorites_recents.dart';
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart';

import '../product_fakes.dart';

void main() {
  late AppDatabase db;
  late DriftFavorites favorites;
  late DriftRecents recents;
  final t0 = DateTime.utc(2026, 12, 9, 8);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    favorites = DriftFavorites(db, 'user-a');
    recents = DriftRecents(db, 'user-a');
  });

  tearDown(() => db.close());

  Future<List<FavoriteRow>> favoriteRows() =>
      db.select(db.favoriteProducts).get();

  group('favorites', () {
    test('toggling a product adds a live favorite with its snapshot', () async {
      final result = await favorites.toggle(
        ownProduct(id: 'p1', name: 'Skyr'),
        id: 'f1',
        now: t0,
      );

      expect(result, FavoriteToggle.added);
      final list = await favorites.watchFavorites().first;
      expect(list.single.key, 'own:p1');
      expect(list.single.name, 'Skyr');
      expect(list.single.kcalPer100, 63);
    });

    test('toggling again soft deletes the row and keeps a tombstone', () async {
      await favorites.toggle(ownProduct(), id: 'f1', now: t0);

      final later = t0.add(const Duration(hours: 1));
      final result = await favorites.toggle(ownProduct(), id: 'f2', now: later);

      expect(result, FavoriteToggle.removed);
      expect(await favorites.watchFavorites().first, isEmpty);
      final row = (await favoriteRows()).single;
      expect(row.id, 'f1');
      expect(row.deletedAt?.toUtc(), later);
      expect(row.updatedAt.toUtc(), later);
    });

    test(
      'marking again after removing brings the same row back, with the same id (D-77)',
      () async {
        await favorites.toggle(ownProduct(), id: 'f1', now: t0);
        await favorites.toggle(ownProduct(), id: 'f2', now: t0);

        final later = t0.add(const Duration(hours: 2));
        final result = await favorites.toggle(
          ownProduct(name: 'Renamed'),
          id: 'f3',
          now: later,
        );

        expect(result, FavoriteToggle.added);
        final row = (await favoriteRows()).single;
        expect(row.id, 'f1', reason: 'the key keeps its one row');
        expect(row.deletedAt, isNull);
        expect(row.updatedAt.toUtc(), later);
        expect(row.productSnapshot, contains('Renamed'));
        expect((await favorites.watchFavorites().first).single.name, 'Renamed');
      },
    );

    test('watchIsFavorite follows the star', () async {
      final states = expectLater(
        favorites.watchIsFavorite('own:p1'),
        emitsInOrder([false, true, false]),
      );
      await pumpEventQueue();

      await favorites.toggle(ownProduct(), id: 'f1', now: t0);
      await pumpEventQueue();
      await favorites.toggle(ownProduct(), id: 'f2', now: t0);

      await states;
    });

    test('the most recently marked favorite comes first', () async {
      await favorites.toggle(
        ownProduct(id: 'a'),
        id: 'f1',
        now: t0,
      );
      await favorites.toggle(
        ownProduct(id: 'b'),
        id: 'f2',
        now: t0.add(const Duration(minutes: 1)),
      );

      final list = await favorites.watchFavorites().first;

      expect(list.map((p) => p.key), ['own:b', 'own:a']);
    });

    test(
      'a favorite of user A is invisible to user B and not toggled by B',
      () async {
        await favorites.toggle(ownProduct(), id: 'f1', now: t0);
        final other = DriftFavorites(db, 'user-b');

        expect(await other.watchFavorites().first, isEmpty);
        expect(await other.watchIsFavorite('own:p1').first, isFalse);
        expect(
          await other.toggle(ownProduct(), id: 'f2', now: t0),
          FavoriteToggle.added,
        );
        expect(await favorites.watchFavorites().first, hasLength(1));
      },
    );

    test('a row whose snapshot does not parse is skipped', () async {
      await favorites.toggle(
        ownProduct(id: 'good'),
        id: 'f1',
        now: t0,
      );
      await db
          .into(db.favoriteProducts)
          .insert(
            FavoriteProductsCompanion.insert(
              id: 'bad',
              userId: 'user-a',
              productKey: 'own:bad',
              productSnapshot: 'not json',
              updatedAt: t0,
            ),
          );

      final list = await favorites.watchFavorites().first;

      expect(list.map((p) => p.key), ['own:good']);
    });

    test('a database error becomes notSaved', () async {
      await db.customStatement('DROP TABLE favorites');

      expect(
        await favorites.toggle(ownProduct(), id: 'f1', now: t0),
        FavoriteToggle.notSaved,
      );
    });
  });

  group('recents', () {
    Future<RecentSave> record(
      String id, {
      required DateTime now,
      double quantity = 100,
      RecentUnit unit = RecentUnit.g,
      int limit = 20,
      DriftRecents? store,
    }) => (store ?? recents).record(
      ownProduct(id: id),
      quantity: quantity,
      unit: unit,
      now: now,
      limit: limit,
    );

    test('stores the product with its last quantity and unit', () async {
      final result = await record(
        'p1',
        now: t0,
        quantity: 2,
        unit: RecentUnit.serving,
      );

      expect(result, isA<RecentSaved>());
      final list = await recents.watchRecents().first;
      expect(list.single.product.key, 'own:p1');
      expect(list.single.quantity, 2);
      expect(list.single.unit, RecentUnit.serving);
      expect(list.single.usedAt, t0);
    });

    test(
      'a product used again is one row, first, with the new quantity',
      () async {
        await record('a', now: t0, quantity: 1);
        await record('b', now: t0.add(const Duration(minutes: 1)));
        await record('a', now: t0.add(const Duration(minutes: 2)), quantity: 7);

        final list = await recents.watchRecents().first;

        expect(list.map((r) => r.product.key), ['own:a', 'own:b']);
        expect(list.first.quantity, 7);
      },
    );

    test('the 21st product removes the oldest (FR-009)', () async {
      for (var i = 1; i <= 21; i++) {
        await record(
          'p${i.toString().padLeft(2, '0')}',
          now: t0.add(Duration(minutes: i)),
        );
      }

      final list = await recents.watchRecents().first;

      expect(list, hasLength(20));
      expect(list.first.product.key, 'own:p21');
      expect(list.map((r) => r.product.key), isNot(contains('own:p01')));
    });

    test(
      'a tie on the time keeps the smaller key and drops the larger',
      () async {
        await record('b', now: t0, limit: 2);
        await record('c', now: t0, limit: 2);
        await record('a', now: t0, limit: 2);

        final list = await recents.watchRecents().first;

        expect(list.map((r) => r.product.key), ['own:a', 'own:b']);
      },
    );

    test('trimming never touches another user', () async {
      final other = DriftRecents(db, 'user-b');
      await record('x', now: t0, store: other);
      await record('a', now: t0.add(const Duration(minutes: 1)), limit: 1);
      await record('b', now: t0.add(const Duration(minutes: 2)), limit: 1);

      expect((await recents.watchRecents().first).map((r) => r.product.key), [
        'own:b',
      ]);
      expect((await other.watchRecents().first).map((r) => r.product.key), [
        'own:x',
      ]);
    });

    test('a row with an unknown unit or a bad snapshot is skipped', () async {
      await record('good', now: t0);
      await record('badunit', now: t0);
      await db.customStatement(
        "UPDATE recents SET last_unit = 'cup' WHERE product_key = 'own:badunit'",
      );
      await record('badjson', now: t0);
      await db.customStatement(
        "UPDATE recents SET product_snapshot = '{' WHERE product_key = 'own:badjson'",
      );

      final list = await recents.watchRecents().first;

      expect(list.map((r) => r.product.key), ['own:good']);
    });

    test('a database error becomes RecentNotSaved', () async {
      await db.customStatement('DROP TABLE recents');

      expect(await record('p1', now: t0), isA<RecentNotSaved>());
    });
  });
}
