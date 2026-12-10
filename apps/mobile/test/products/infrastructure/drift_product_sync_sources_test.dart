import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';
import 'package:lean_tracker/products/infrastructure/drift_favorites_recents.dart';
import 'package:lean_tracker/products/infrastructure/drift_favorites_sync_source.dart';
import 'package:lean_tracker/products/infrastructure/drift_local_products.dart';
import 'package:lean_tracker/products/infrastructure/drift_own_products_sync_source.dart';
import 'package:lean_tracker/products/infrastructure/drift_recents_sync_source.dart';
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart';
import 'package:lean_tracker/products/infrastructure/own_products_table.drift.dart';
import 'package:lean_tracker/products/infrastructure/recents_table.drift.dart';

import '../product_fakes.dart';

final _t0 = DateTime.utc(2026, 12, 9, 8);

Map<String, Object?> remoteOwn({
  String id = 'p1',
  String name = 'Skyr',
  String? barcode = '12345678',
  String unit = 'g',
  double kcal = 63,
  String updatedAt = '2026-12-09T08:00:00.000Z',
  String? deletedAt,
}) => {
  'id': id,
  'name': name,
  'brand': null,
  'barcode': barcode,
  'base_unit': unit,
  'kcal_per_100': kcal,
  'protein_per_100': 11.0,
  'fat_per_100': 0.2,
  'carbs_per_100': 4.0,
  'serving_size': null,
  'is_shared': false,
  'updated_at': updatedAt,
  'deleted_at': deletedAt,
};

Map<String, Object?> remoteFavorite({
  String id = 'f1',
  String key = 'off:5901234123457',
  Object? snapshot = const {'name': 'Cola'},
  String updatedAt = '2026-12-09T08:00:00.000Z',
  String? deletedAt,
}) => {
  'id': id,
  'product_key': key,
  'product_snapshot': snapshot,
  'updated_at': updatedAt,
  'deleted_at': deletedAt,
};

Map<String, Object?> remoteRecent({
  String key = 'off:5901234123457',
  double quantity = 150,
  String unit = 'g',
  String usedAt = '2026-12-09T08:00:00.000Z',
}) => {
  'product_key': key,
  'product_snapshot': {'name': 'Cola'},
  'last_quantity': quantity,
  'last_unit': unit,
  'last_used_at': usedAt,
};

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));

  tearDown(() => db.close());

  group('pending on every local write path (FR-013)', () {
    test('saveOwn marks the product pending, new and edited', () async {
      final local = DriftLocalProducts(db, 'user-a');
      await local.saveOwn(ownProduct());
      await (db.update(
        db.ownProducts,
      )).write(const OwnProductsCompanion(pending: Value(false)));

      await local.saveOwn(ownProduct(name: 'Edited'));

      expect((await db.select(db.ownProducts).getSingle()).pending, isTrue);
    });

    test('a soft delete of an own product is pending', () async {
      final local = DriftLocalProducts(db, 'user-a');
      await local.saveOwn(ownProduct());
      await (db.update(
        db.ownProducts,
      )).write(const OwnProductsCompanion(pending: Value(false)));

      await local.saveOwn(ownProduct(deletedAt: _t0));

      expect((await db.select(db.ownProducts).getSingle()).pending, isTrue);
    });

    test(
      'toggle marks the favorite pending: added, removed and added again',
      () async {
        final favorites = DriftFavorites(db, 'user-a');
        Future<bool> pending() async =>
            (await db.select(db.favoriteProducts).getSingle()).pending;
        Future<void> synced() => (db.update(
          db.favoriteProducts,
        )).write(const FavoriteProductsCompanion(pending: Value(false)));

        await favorites.toggle(ownProduct(), id: 'f1', now: _t0);
        expect(await pending(), isTrue);
        await synced();
        await favorites.toggle(ownProduct(), id: 'f2', now: _t0);
        expect(await pending(), isTrue);
        await synced();
        await favorites.toggle(ownProduct(), id: 'f3', now: _t0);
        expect(await pending(), isTrue);
      },
    );

    test(
      'record marks the recent pending, also when it replaces a synced row',
      () async {
        final recents = DriftRecents(db, 'user-a');
        Future<void> use() => recents.record(
          offProduct(),
          quantity: 100,
          unit: RecentUnit.g,
          now: _t0,
          limit: 20,
        );
        await use();
        await (db.update(
          db.recentProducts,
        )).write(const RecentProductsCompanion(pending: Value(false)));

        await use();

        expect(
          (await db.select(db.recentProducts).getSingle()).pending,
          isTrue,
        );
      },
    );
  });

  group('own products', () {
    late DriftOwnProductsSyncSource source;
    late DriftLocalProducts local;

    setUp(() {
      source = DriftOwnProductsSyncSource(db, 'user-a');
      local = DriftLocalProducts(db, 'user-a');
    });

    test('is the products collection', () {
      expect(source.collection, 'products');
    });

    test('lists pending products as contract JSON with the UTC time', () async {
      await local.saveOwn(ownProduct(barcode: '12345678'));

      final record = (await source.pending(10)).single;

      expect(record.key, 'p1');
      expect(record.updatedAt.isUtc, isTrue);
      expect(record.json['name'], 'Skyr');
      expect(record.json['barcode'], '12345678');
      expect(record.json['base_unit'], 'g');
      expect(record.json['kcal_per_100'], 63);
      expect(record.json['is_shared'], false);
      expect(record.json['deleted_at'], isNull);
      expect(await source.pendingKeys(), {'p1'});
      expect(await source.watchPendingCount().first, 1);
    });

    test('a deleted product travels as a tombstone', () async {
      await local.saveOwn(ownProduct(deletedAt: _t0));

      expect((await source.pending(10)).single.json['deleted_at'], isNotNull);
    });

    test('markSynced clears pending for the sent stamp only', () async {
      await local.saveOwn(ownProduct());
      final sent = (await source.pending(10)).single;

      await source.markSynced(
        'p1',
        sent.updatedAt.add(const Duration(minutes: 1)),
      );
      expect(await source.pendingKeys(), {'p1'});
      await source.markSynced('p1', sent.updatedAt);
      expect(await source.pendingKeys(), isEmpty);
    });

    test('applyRemote writes a valid product as not pending', () async {
      await source.applyRemote(remoteOwn());

      final row = await db.select(db.ownProducts).getSingle();
      expect(row.name, 'Skyr');
      expect(row.userId, 'user-a');
      expect(row.pending, isFalse);
      expect(await local.findOwn('p1'), isNotNull);
    });

    test('applyRemote of a tombstone hides the product', () async {
      await source.applyRemote(remoteOwn());
      await source.applyRemote(
        remoteOwn(
          updatedAt: '2026-12-10T08:00:00.000Z',
          deletedAt: '2026-12-10T08:00:00.000Z',
        ),
      );

      expect(await local.findOwn('p1'), isNull);
    });

    final invalid = <String, Map<String, Object?>>{
      'an empty name': remoteOwn(name: ''),
      'a name over 120 characters': remoteOwn(name: 'x' * 121),
      'a short barcode': remoteOwn(barcode: '123'),
      'a barcode with letters': remoteOwn(barcode: '1234abcd'),
      'an unknown unit': remoteOwn(unit: 'oz'),
      'kcal over the limit': remoteOwn(kcal: 10000),
      'negative kcal': remoteOwn(kcal: -1),
      'no id': remoteOwn(id: ''),
      'missing fields': {'id': 'p1'},
    };
    invalid.forEach((name, json) {
      test('applyRemote ignores a product with $name', () async {
        await source.applyRemote(json);

        expect(await db.select(db.ownProducts).get(), isEmpty);
      });
    });

    test('keyOf is the id for a valid product and null otherwise', () {
      expect(source.keyOf(remoteOwn(id: 'k1')), 'k1');
      expect(source.keyOf(remoteOwn(unit: 'oz')), isNull);
    });

    test(
      'discard keeps a local tombstone that is not pending (BR-007)',
      () async {
        await local.saveOwn(ownProduct(barcode: '12345678'));

        await source.discard('p1');

        final row = await db.select(db.ownProducts).getSingle();
        expect(row.deletedAt, isNotNull);
        expect(row.pending, isFalse);
        expect(await local.findOwn('p1'), isNull);
        expect(await source.pendingKeys(), isEmpty);
      },
    );

    test('works on the rows of its user only', () async {
      await DriftLocalProducts(db, 'user-b').saveOwn(ownProduct(id: 'theirs'));
      await local.saveOwn(ownProduct(id: 'mine'));

      expect(await source.pendingKeys(), {'mine'});
      await source.discard('theirs');
      await source.clear();

      final left = await db.select(db.ownProducts).get();
      expect([for (final r in left) r.id], ['theirs']);
      expect(left.single.deletedAt, isNull);
    });
  });

  group('favorites', () {
    late DriftFavoritesSyncSource source;
    late DriftFavorites favorites;

    setUp(() {
      source = DriftFavoritesSyncSource(db, 'user-a');
      favorites = DriftFavorites(db, 'user-a');
    });

    test(
      'is the favorites collection and its key is the product key',
      () async {
        await favorites.toggle(offProduct(), id: 'f1', now: _t0);

        final record = (await source.pending(10)).single;

        expect(source.collection, 'favorites');
        expect(record.key, 'off:5901234123457');
        expect(record.json['id'], 'f1');
        expect(record.json['product_key'], 'off:5901234123457');
        expect(record.json['product_snapshot'], isA<Map<String, Object?>>());
        expect((record.json['product_snapshot'] as Map)['name'], 'Off skyr');
        expect(record.json['deleted_at'], isNull);
        expect(await source.pendingKeys(), {'off:5901234123457'});
      },
    );

    test('a removed favorite travels as a tombstone', () async {
      await favorites.toggle(offProduct(), id: 'f1', now: _t0);
      await favorites.toggle(offProduct(), id: 'f2', now: _t0);

      expect((await source.pending(10)).single.json['deleted_at'], isNotNull);
    });

    test(
      'markSynced works by key and clears pending for the sent stamp',
      () async {
        await favorites.toggle(offProduct(), id: 'f1', now: _t0);
        final sent = (await source.pending(10)).single;

        await source.markSynced(sent.key, sent.updatedAt);

        expect(await source.pendingKeys(), isEmpty);
      },
    );

    test(
      'applyRemote writes a valid favorite as not pending and it shows in the list',
      () async {
        await source.applyRemote(
          remoteFavorite(
            snapshot: jsonDecode(
              '{"id":"off-1","name":"Cola","unit":"ml","kcal":42,"protein":0,"fat":0,"carbs":10.6,"barcode":"5901234123457"}',
            ),
          ),
        );

        final row = await db.select(db.favoriteProducts).getSingle();
        expect(row.pending, isFalse);
        expect(row.id, 'f1');
        expect((await favorites.watchFavorites().first).single.name, 'Cola');
      },
    );

    test(
      'applyRemote overwrites the local row of the same key, id included (D-77)',
      () async {
        await favorites.toggle(offProduct(), id: 'local-id', now: _t0);
        await source.markSynced('off:5901234123457', _t0);

        await source.applyRemote(
          remoteFavorite(
            id: 'server-id',
            updatedAt: '2026-12-10T08:00:00.000Z',
            deletedAt: '2026-12-10T08:00:00.000Z',
          ),
        );

        final row = await db.select(db.favoriteProducts).getSingle();
        expect(row.id, 'server-id');
        expect(row.deletedAt, isNotNull);
        expect(await favorites.watchFavorites().first, isEmpty);
      },
    );

    test(
      'applyRemote takes the remote id from a row of another key without breaking the primary key',
      () async {
        await favorites.toggle(
          offProduct(barcode: '5901234123400'),
          id: 'shared-id',
          now: _t0,
        );

        await source.applyRemote(remoteFavorite(id: 'shared-id'));

        final rows = await db.select(db.favoriteProducts).get();
        expect([for (final r in rows) r.productKey], ['off:5901234123457']);
      },
    );

    final invalid = <String, Map<String, Object?>>{
      'a bad key': remoteFavorite(key: 'nope'),
      'an empty key part': remoteFavorite(key: 'x'),
      'a snapshot that is not an object': remoteFavorite(snapshot: 'text'),
      'a snapshot that is too big': remoteFavorite(snapshot: {'x': 'y' * 9000}),
      'no id': remoteFavorite(id: ''),
      'missing fields': {'id': 'f1'},
    };
    invalid.forEach((name, json) {
      test('applyRemote ignores a favorite with $name', () async {
        await source.applyRemote(json);

        expect(await db.select(db.favoriteProducts).get(), isEmpty);
      });
    });

    test(
      'keyOf is the product key for a valid favorite and null otherwise',
      () {
        expect(source.keyOf(remoteFavorite()), 'off:5901234123457');
        expect(source.keyOf(remoteFavorite(key: 'nope')), isNull);
      },
    );

    test('discard and clear touch the rows of this user only', () async {
      await favorites.toggle(offProduct(), id: 'f1', now: _t0);
      await DriftFavorites(
        db,
        'user-b',
      ).toggle(offProduct(), id: 'f9', now: _t0);

      await source.discard('off:5901234123457');
      await source.clear();

      final left = await db.select(db.favoriteProducts).get();
      expect([for (final r in left) r.userId], ['user-b']);
    });
  });

  group('recents', () {
    late DriftRecentsSyncSource source;
    late DriftRecents recents;

    setUp(() {
      source = DriftRecentsSyncSource(db, 'user-a');
      recents = DriftRecents(db, 'user-a');
    });

    Future<void> use(Product p, DateTime at, {double quantity = 100}) => recents
        .record(p, quantity: quantity, unit: RecentUnit.g, now: at, limit: 20);

    test('is the recents collection; the stamp is last_used_at', () async {
      await use(offProduct(), _t0, quantity: 150);

      final record = (await source.pending(10)).single;

      expect(source.collection, 'recents');
      expect(record.key, 'off:5901234123457');
      expect(record.updatedAt, _t0);
      expect(record.json['last_quantity'], 150);
      expect(record.json['last_unit'], 'g');
      expect(record.json['last_used_at'], '2026-12-09T08:00:00.000Z');
      expect((record.json['product_snapshot'] as Map)['name'], 'Off skyr');
      expect(await source.watchPendingCount().first, 1);
    });

    test('markSynced clears pending for the sent last_used_at only', () async {
      await use(offProduct(), _t0);
      final sent = (await source.pending(10)).single;

      await source.markSynced(
        sent.key,
        sent.updatedAt.add(const Duration(seconds: 30)),
      );
      expect(await source.pendingKeys(), isNotEmpty);
      await source.markSynced(sent.key, sent.updatedAt);
      expect(await source.pendingKeys(), isEmpty);
    });

    test(
      'applyRemote writes a valid recent as not pending and it shows in the list',
      () async {
        await source.applyRemote(remoteRecent());

        final row = await db.select(db.recentProducts).getSingle();
        expect(row.pending, isFalse);
        expect(row.lastQuantity, 150);
      },
    );

    test('applyRemote replaces the recent of the same key', () async {
      await source.applyRemote(remoteRecent(quantity: 100));
      await source.applyRemote(
        remoteRecent(quantity: 250, usedAt: '2026-12-10T08:00:00.000Z'),
      );

      final row = await db.select(db.recentProducts).getSingle();
      expect(row.lastQuantity, 250);
    });

    test(
      'applyRemote trims the list to the 20 newest, like the server',
      () async {
        for (var i = 0; i < 22; i++) {
          await source.applyRemote(
            remoteRecent(
              key: 'off:59012341234${i.toString().padLeft(2, '0')}',
              usedAt: _t0.add(Duration(minutes: i)).toIso8601String(),
            ),
          );
        }

        final keys = [
          for (final r in await db.select(db.recentProducts).get())
            r.productKey,
        ];
        expect(keys, hasLength(20));
        expect(keys, isNot(contains('off:5901234123400')));
        expect(keys, isNot(contains('off:5901234123401')));
        expect(keys, contains('off:5901234123421'));
      },
    );

    final invalid = <String, Map<String, Object?>>{
      'a bad key': remoteRecent(key: 'nope'),
      'quantity zero': remoteRecent(quantity: 0),
      'quantity over the limit': remoteRecent(quantity: 10001),
      'an unknown unit': remoteRecent(unit: 'cup'),
      'missing fields': {'product_key': 'off:5901234123457'},
    };
    invalid.forEach((name, json) {
      test('applyRemote ignores a recent with $name', () async {
        await source.applyRemote(json);

        expect(await db.select(db.recentProducts).get(), isEmpty);
      });
    });

    test('keyOf is the product key for a valid recent and null otherwise', () {
      expect(source.keyOf(remoteRecent()), 'off:5901234123457');
      expect(source.keyOf(remoteRecent(unit: 'cup')), isNull);
    });

    test('discard and clear touch the rows of this user only', () async {
      await use(offProduct(), _t0);
      await DriftRecents(db, 'user-b').record(
        offProduct(),
        quantity: 1,
        unit: RecentUnit.g,
        now: _t0,
        limit: 20,
      );

      await source.discard('off:5901234123457');
      await source.clear();

      final left = await db.select(db.recentProducts).get();
      expect([for (final r in left) r.userId], ['user-b']);
    });
  });
}
