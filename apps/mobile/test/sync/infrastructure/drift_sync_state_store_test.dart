import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';
import 'package:lean_tracker/sync/infrastructure/drift_sync_state_store.dart';

void main() {
  late AppDatabase db;
  late DriftSyncStateStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = DriftSyncStateStore(db, 'user-a');
  });

  tearDown(() => db.close());

  test('a user without a saved state has the initial one', () async {
    expect(await store.load(), const SyncState());
  });

  test(
    'updates run one after another and keep each other\'s fields (R8)',
    () async {
      await store.save(const SyncState(cursor: 5));

      await Future.wait([
        store.update((s) => s.copyWith(failedCount: 2)),
        store.update((s) => s.copyWith(historyComplete: true)),
        store.update((s) => s.copyWith(cursor: s.cursor + 1)),
      ]);

      final read = await store.load();
      expect(read.failedCount, 2);
      expect(read.historyComplete, isTrue);
      expect(read.cursor, 6);
    },
  );

  test('saves and reads back every field', () async {
    final state = SyncState(
      cursor: 42,
      lastSyncAt: DateTime.utc(2026, 12, 10, 12, 30),
      historyFrom: const LocalDate(2026, 12, 4),
      historyComplete: true,
      fullPullPending: true,
      initialPullDone: true,
      failedCount: 3,
    );

    await store.save(state);
    final read = await store.load();

    expect(read.cursor, 42);
    expect(read.lastSyncAt?.toUtc(), DateTime.utc(2026, 12, 10, 12, 30));
    expect(read.historyFrom, const LocalDate(2026, 12, 4));
    expect(read.historyComplete, isTrue);
    expect(read.fullPullPending, isTrue);
    expect(read.initialPullDone, isTrue);
    expect(read.failedCount, 3);
  });

  test('saving again replaces the state and stays one row', () async {
    await store.save(const SyncState(cursor: 1));
    await store.save(const SyncState(cursor: 2));

    expect((await store.load()).cursor, 2);
    expect(await db.select(db.syncStates).get(), hasLength(1));
  });

  test('watch emits the initial state and then every change', () async {
    final cursors = expectLater(
      store.watch().map((s) => s.cursor),
      emitsInOrder([0, 5, 9]),
    );
    await pumpEventQueue();

    await store.save(const SyncState(cursor: 5));
    await pumpEventQueue();
    await store.save(const SyncState(cursor: 9));

    await cursors;
  });

  test('the state of another user is not seen (BR-001)', () async {
    await DriftSyncStateStore(db, 'user-b').save(const SyncState(cursor: 77));

    expect((await store.load()).cursor, 0);
  });

  group('fetched days', () {
    test('are remembered per day and read back within a range', () async {
      await store.addFetchedDays(
        const LocalDate(2026, 11, 20),
        const LocalDate(2026, 11, 22),
      );

      final inside = await store.fetchedDays(
        const LocalDate(2026, 11, 21),
        const LocalDate(2026, 11, 30),
      );

      expect(inside, {
        const LocalDate(2026, 11, 21),
        const LocalDate(2026, 11, 22),
      });
    });

    test('adding a day twice is harmless', () async {
      const day = LocalDate(2026, 11, 20);
      await store.addFetchedDays(day, day);
      await store.addFetchedDays(day, day);

      expect(await store.fetchedDays(day, day), {day});
    });

    test('of another user are not seen', () async {
      const day = LocalDate(2026, 11, 20);
      await DriftSyncStateStore(db, 'user-b').addFetchedDays(day, day);

      expect(await store.fetchedDays(day, day), isEmpty);
    });
  });

  group('atomically', () {
    test('commits what the action wrote', () async {
      await store.atomically(() async {
        await store.save(const SyncState(cursor: 8));
      });

      expect((await store.load()).cursor, 8);
    });

    test('rolls everything back when the action throws', () async {
      await store.save(const SyncState(cursor: 1));

      await expectLater(
        store.atomically(() async {
          await store.save(const SyncState(cursor: 99));
          throw StateError('killed mid-page');
        }),
        throwsStateError,
      );

      expect((await store.load()).cursor, 1);
    });
  });

  test(
    'clear forgets the state and the fetched days of this user only',
    () async {
      const day = LocalDate(2026, 11, 20);
      final other = DriftSyncStateStore(db, 'user-b');
      await store.save(const SyncState(cursor: 5));
      await store.addFetchedDays(day, day);
      await other.save(const SyncState(cursor: 6));
      await other.addFetchedDays(day, day);

      await store.clear();

      expect(await store.load(), const SyncState());
      expect(await store.fetchedDays(day, day), isEmpty);
      expect((await other.load()).cursor, 6);
      expect(await other.fetchedDays(day, day), {day});
    },
  );
}
