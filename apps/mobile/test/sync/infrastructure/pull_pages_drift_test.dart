import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entries_sync_source.dart';
import 'package:lean_tracker/products/infrastructure/drift_favorites_sync_source.dart';
import 'package:lean_tracker/sync/application/pull_pages.dart';
import 'package:lean_tracker/sync/application/sync_api.dart';
import 'package:lean_tracker/sync/application/sync_source.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';
import 'package:lean_tracker/sync/infrastructure/drift_sync_state_store.dart';

import '../application/fakes.dart';

/// A favorites source that fails when the server's row is written, after the entries of the same page
/// were already written.
class _FailingSource implements SyncSource {
  _FailingSource(this._inner);

  final SyncSource _inner;

  @override
  String get collection => _inner.collection;

  @override
  Stream<int> watchPendingCount() => _inner.watchPendingCount();

  @override
  Future<List<SyncRecord>> pending(int limit) => _inner.pending(limit);

  @override
  Future<Set<String>> pendingKeys() => _inner.pendingKeys();

  @override
  String? keyOf(Map<String, Object?> json) => _inner.keyOf(json);

  @override
  Future<void> markSynced(String key, DateTime updatedAt) =>
      _inner.markSynced(key, updatedAt);

  @override
  Future<void> applyRemote(Map<String, Object?> json) async =>
      throw StateError('disk full');

  @override
  Future<void> discard(String key) => _inner.discard(key);

  @override
  Future<void> clear() => _inner.clear();
}

const _entry = <String, Object?>{
  'id': 'e1',
  'entry_date': '2026-12-09',
  'meal': 'lunch',
  'product_name': 'Oats',
  'source': 'off',
  'source_ref': '5900000000000',
  'base_unit': 'g',
  'kcal_per_100': 370.0,
  'protein_per_100': 13.0,
  'fat_per_100': 7.0,
  'carbs_per_100': 60.0,
  'quantity': 80.0,
  'unit': 'g',
  'serving_size': null,
  'updated_at': '2026-12-09T12:00:00.000Z',
  'deleted_at': null,
};

const _favorite = <String, Object?>{
  'id': 'f1',
  'product_key': 'off:5901234123457',
  'product_snapshot': {'name': 'Cola'},
  'updated_at': '2026-12-09T12:00:00.000Z',
  'deleted_at': null,
};

void main() {
  late AppDatabase db;
  late DriftSyncStateStore state;
  late FakeApi api;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    state = DriftSyncStateStore(db, 'u1');
    await state.save(const SyncState(cursor: 3));
    api = FakeApi()
      ..onPull = (cursor, entriesFrom) async => const ApiOk(
        PullPage(
          changes: {
            'entries': [_entry],
            'favorites': [_favorite],
          },
          nextCursor: 9,
          hasMore: false,
        ),
      );
  });

  tearDown(() => db.close());

  PullPages pullWith(SyncSource favorites) => PullPages(
    sources: [DriftEntriesSyncSource(db, 'u1'), favorites],
    api: api,
    state: state,
  );

  test(
    'a page that fails halfway leaves the rows and the cursor as before',
    () async {
      final pull = pullWith(_FailingSource(DriftFavoritesSyncSource(db, 'u1')));

      await expectLater(pull.call(), throwsStateError);

      expect((await state.load()).cursor, 3);
      expect(await db.select(db.diaryEntries).get(), isEmpty);
      expect(await db.select(db.favoriteProducts).get(), isEmpty);
    },
  );

  test('a page that works saves its rows and moves the cursor', () async {
    final pull = pullWith(DriftFavoritesSyncSource(db, 'u1'));

    await pull.call();

    expect((await state.load()).cursor, 9);
    final entry = await db.select(db.diaryEntries).getSingle();
    expect(entry.id, 'e1');
    expect(entry.pending, isFalse);
    expect(await db.select(db.favoriteProducts).get(), hasLength(1));
  });
}
