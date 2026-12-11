import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/sync/application/backfill_history.dart';
import 'package:lean_tracker/sync/application/ensure_days.dart';
import 'package:lean_tracker/sync/application/sync_api.dart';
import 'package:lean_tracker/sync/application/sync_outcome.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

import 'fakes.dart';

EntriesPage _page(List<Json> items, {String? next, bool older = false}) =>
    EntriesPage(items: items, nextAfter: next, hasOlder: older);

void main() {
  group('BackfillHistory', () {
    late FakeSource entries;
    late FakeApi api;

    setUp(() {
      entries = FakeSource('entries');
      api = FakeApi();
    });

    BackfillHistory backfill(FakeStateStore store) =>
        BackfillHistory(sources: [entries], api: api, state: store);

    test(
      'fetches 30 days before historyFrom and stops when the server has no older entries',
      () async {
        final store = FakeStateStore(
          SyncState(
            initialPullDone: true,
            historyFrom: const LocalDate(2026, 12, 4),
          ),
        );
        api.onEntries = (from, to, after) async =>
            ApiOk(_page([remote('old')], older: false));

        final outcome = await backfill(store)();

        expect(outcome, SyncOutcome.ok);
        expect(api.entryCalls.single.from, '2026-11-04');
        expect(api.entryCalls.single.to, '2026-12-03');
        expect(entries.applied.single['key'], 'old');
        expect(store.state.historyComplete, isTrue);
        expect(store.state.historyFrom, const LocalDate(2026, 11, 4));
      },
    );

    test('goes on batch by batch while there are older entries', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );
      api.onEntries = (from, to, after) async =>
          ApiOk(_page(const [], older: from != '2026-09-05'));

      await backfill(store)();

      expect(api.entryCalls.map((c) => c.from), [
        '2026-11-04',
        '2026-10-05',
        '2026-09-05',
      ]);
      expect(store.state.historyComplete, isTrue);
    });

    test('reads every page of a batch with its keyset', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );
      api.onEntries = (from, to, after) async => after == null
          ? ApiOk(_page([remote('a')], next: 'k1', older: false))
          : ApiOk(_page([remote('b')], older: false));

      await backfill(store)();

      expect(api.entryCalls.map((c) => c.after), [null, 'k1']);
      expect(entries.applied.map((r) => r['key']), ['a', 'b']);
    });

    test('does not overwrite a pending entry', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );
      entries.edit('mine', DateTime.utc(2026, 12, 9));
      api.onEntries = (from, to, after) async =>
          ApiOk(_page([remote('mine'), remote('other')]));

      await backfill(store)();

      expect(entries.applied.map((r) => r['key']), ['other']);
    });

    test(
      'a failed batch keeps historyFrom so the next run repeats it',
      () async {
        final store = FakeStateStore(
          SyncState(
            initialPullDone: true,
            historyFrom: const LocalDate(2026, 12, 4),
          ),
        );
        api.onEntries = (from, to, after) async => const ApiOffline();

        final outcome = await backfill(store)();

        expect(outcome, SyncOutcome.offline);
        expect(store.state.historyFrom, const LocalDate(2026, 12, 4));
        expect(store.state.historyComplete, isFalse);
      },
    );

    test('does nothing before the first pull', () async {
      final store = FakeStateStore(
        SyncState(historyFrom: const LocalDate(2026, 12, 4)),
      );

      await backfill(store)();

      expect(api.entryCalls, isEmpty);
    });

    test('does nothing when the history is complete', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyComplete: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );

      await backfill(store)();

      expect(api.entryCalls, isEmpty);
    });

    test('stops when cancelled', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );
      api.onEntries = (from, to, after) async =>
          ApiOk(_page(const [], older: true));
      var batches = 0;

      await backfill(store)(isCancelled: () => batches++ >= 2);

      expect(api.entryCalls, hasLength(2));
    });
  });

  group('EnsureDays', () {
    late FakeSource entries;
    late FakeApi api;
    const today = LocalDate(2026, 12, 10);

    setUp(() {
      entries = FakeSource('entries');
      api = FakeApi();
    });

    EnsureDays ensure(FakeStateStore store) =>
        EnsureDays(sources: [entries], api: api, state: store);

    test('is available without a call for a day inside the window', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );

      expect(await ensure(store)(today, today), DayAvailability.available);
      expect(api.entryCalls, isEmpty);
    });

    test('fetches a day older than the window and remembers it', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );
      const day = LocalDate(2026, 11, 20);
      api.onEntries = (from, to, after) async => ApiOk(_page([remote('old')]));

      final first = await ensure(store)(day, day);
      final second = await ensure(store)(day, day);

      expect(first, DayAvailability.available);
      expect(second, DayAvailability.available);
      expect(api.entryCalls, hasLength(1));
      expect(entries.applied.single['key'], 'old');
      expect(store.fetched, {day});
    });

    test('asks only for the span of the missing days', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );

      await ensure(store)(
        const LocalDate(2026, 11, 30),
        const LocalDate(2026, 12, 6),
      );

      expect(api.entryCalls.single.from, '2026-11-30');
      expect(api.entryCalls.single.to, '2026-12-03');
    });

    test('is offlineMissing when the day cannot be fetched', () async {
      final store = FakeStateStore(
        SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );
      const day = LocalDate(2026, 11, 20);
      api.onEntries = (from, to, after) async => const ApiOffline();

      expect(await ensure(store)(day, day), DayAvailability.offlineMissing);
      expect(store.fetched, isEmpty);
    });

    test('is available for any day once the history is complete', () async {
      final store = FakeStateStore(
        SyncState(initialPullDone: true, historyComplete: true),
      );

      expect(
        await ensure(store)(
          const LocalDate(2019, 1, 1),
          const LocalDate(2019, 1, 7),
        ),
        DayAvailability.available,
      );
      expect(api.entryCalls, isEmpty);
    });

    test(
      'is offlineMissing before the first pull when the network is down',
      () async {
        final store = FakeStateStore();
        api.onEntries = (from, to, after) async => const ApiOffline();

        expect(
          await ensure(store)(today, today),
          DayAvailability.offlineMissing,
        );
      },
    );
  });
}
