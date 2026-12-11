import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entries_sync_source.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';
import 'package:lean_tracker/products/infrastructure/drift_favorites_recents.dart';
import 'package:lean_tracker/products/infrastructure/drift_favorites_sync_source.dart';
import 'package:lean_tracker/products/infrastructure/drift_local_products.dart';
import 'package:lean_tracker/products/infrastructure/drift_own_products_sync_source.dart';
import 'package:lean_tracker/products/infrastructure/drift_recents_sync_source.dart';
import 'package:lean_tracker/settings/application/goals_repository.dart';
import 'package:lean_tracker/settings/domain/goals.dart';
import 'package:lean_tracker/settings/infrastructure/drift_goals_repository.dart';
import 'package:lean_tracker/settings/infrastructure/drift_goals_sync_source.dart';
import 'package:lean_tracker/sync/application/initial_pull.dart';
import 'package:lean_tracker/sync/application/pull_pages.dart';
import 'package:lean_tracker/sync/application/run_sync_cycle.dart';
import 'package:lean_tracker/sync/application/sync_outcome.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';
import 'package:lean_tracker/sync/infrastructure/drift_sync_state_store.dart';

import '../../products/product_fakes.dart';
import '../application/fakes.dart';
import '../support/fake_sync_server.dart';

const _userId = 'u1';
final _t0 = DateTime.utc(2026, 12, 9, 8);

/// One phone: its own database, the five real sources and a real sync cycle against the shared server.
class _Phone {
  _Phone(FakeSyncServer server) : db = AppDatabase(NativeDatabase.memory()) {
    final clock = FixedClock(DateTime.utc(2026, 12, 10, 12));
    final sources = [
      DriftEntriesSyncSource(db, _userId),
      DriftOwnProductsSyncSource(db, _userId),
      DriftFavoritesSyncSource(db, _userId),
      DriftRecentsSyncSource(db, _userId),
      DriftGoalsSyncSource(db, _userId),
    ];
    final state = DriftSyncStateStore(db, _userId);
    final pull = PullPages(sources: sources, api: server, state: state);
    cycle = RunSyncCycle(
      sources: sources,
      api: server,
      state: state,
      clock: clock,
      initialPull: InitialPull(state: state, pull: pull, clock: clock),
      pull: pull,
    );
    products = DriftLocalProducts(db, _userId);
    favorites = DriftFavorites(db, _userId);
    recents = DriftRecents(db, _userId);
    goals = DriftGoalsRepository(db, _userId, clock);
  }

  final AppDatabase db;
  late final RunSyncCycle cycle;
  late final DriftLocalProducts products;
  late final DriftFavorites favorites;
  late final DriftRecents recents;
  late final DriftGoalsRepository goals;

  Future<void> sync() async => expect(await cycle(), SyncOutcome.ok);

  Future<List<bool>> pendingFlags() async => [
    for (final r in await db.select(db.ownProducts).get()) r.pending,
    for (final r in await db.select(db.favoriteProducts).get()) r.pending,
    for (final r in await db.select(db.recentProducts).get()) r.pending,
    for (final r in await db.select(db.localGoals).get()) r.pending,
  ];
}

void main() {
  late FakeSyncServer server;
  late _Phone a;
  late _Phone b;

  setUp(() async {
    server = FakeSyncServer();
    a = _Phone(server);
    b = _Phone(server);
    // Both phones are past their first pull, so the cycle is a plain push then pull.
    for (final phone in [a, b]) {
      await DriftSyncStateStore(
        phone.db,
        _userId,
      ).save(const SyncState(initialPullDone: true));
    }
  });

  tearDown(() async {
    await a.db.close();
    await b.db.close();
  });

  test('every collection written on phone A shows up on phone B', () async {
    await a.products.saveOwn(ownProduct(barcode: '12345678'));
    await a.favorites.toggle(offProduct(), id: 'f1', now: _t0);
    await a.recents.record(
      offProduct(),
      quantity: 150,
      unit: RecentUnit.g,
      now: _t0,
      limit: 20,
    );
    const goals = Goals(kcal: 2000, protein: 120, fat: 60, carbs: 220);
    await a.goals.save(goals);

    await a.sync();
    await b.sync();

    final product = await b.products.findOwn('p1');
    expect(product?.name, 'Skyr');
    expect(product?.barcode, '12345678');
    expect(await b.favorites.watchIsFavorite(offProduct().key).first, isTrue);
    final recent = (await b.recents.watchRecents().first).single;
    expect(recent.product.key, offProduct().key);
    expect(recent.quantity, 150);
    expect(recent.unit, RecentUnit.g);
    expect(await b.goals.watch().first, isA<GoalsFound>());
    expect(((await b.goals.watch().first) as GoalsFound).goals, goals);
    expect(await b.pendingFlags(), everyElement(isFalse));
    expect(await a.pendingFlags(), everyElement(isFalse));
    expect(await a.pendingFlags(), hasLength(4));
  });

  test('a version the server keeps overwrites the row of phone A', () async {
    server.seed('products', {
      'id': 'p1',
      'name': 'Server skyr',
      'brand': null,
      'barcode': null,
      'base_unit': 'g',
      'kcal_per_100': 70.0,
      'protein_per_100': 11.0,
      'fat_per_100': 0.2,
      'carbs_per_100': 4.0,
      'serving_size': null,
      'is_shared': false,
      'updated_at': '2026-12-05T08:00:00.000Z',
      'deleted_at': null,
    });
    // A's own edit of the same product is older (2026-12-01), so the server keeps its version.
    await a.products.saveOwn(ownProduct());

    await a.sync();

    expect((await a.products.findOwn('p1'))?.name, 'Server skyr');
    final row = await a.db.select(a.db.ownProducts).getSingle();
    expect(row.pending, isFalse);
    expect(row.updatedAt.toUtc(), DateTime.utc(2026, 12, 5, 8));
  });
}
