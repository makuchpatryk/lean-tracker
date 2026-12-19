import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/sync/application/backfill_history.dart';
import 'package:lean_tracker/sync/application/initial_pull.dart';
import 'package:lean_tracker/sync/application/pull_pages.dart';
import 'package:lean_tracker/sync/application/run_sync_cycle.dart';
import 'package:lean_tracker/sync/application/sync_api.dart';
import 'package:lean_tracker/sync/application/sync_engine.dart';
import 'package:lean_tracker/sync/application/sync_outcome.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import 'fakes.dart';

final _now = DateTime.utc(2026, 12, 10, 12);

class _Env {
  _Env({SyncState state = const SyncState(initialPullDone: true)})
    : store = FakeStateStore(state) {
    final sources = [source];
    final pull = PullPages(sources: sources, api: api, state: store);
    engine = SyncEngine(
      sources: sources,
      cycle: RunSyncCycle(
        sources: sources,
        api: api,
        state: store,
        clock: FixedClock(_now),
        initialPull: InitialPull(
          state: store,
          pull: pull,
          clock: FixedClock(_now),
        ),
        pull: pull,
      ),
      backfill: BackfillHistory(sources: sources, api: api, state: store),
      scheduler: scheduler,
    );
  }

  final source = FakeSource('entries');
  final api = FakeApi();
  final scheduler = FakeScheduler();
  final FakeStateStore store;
  late final SyncEngine engine;
}

DateTime _at(int minute) => DateTime.utc(2026, 12, 10, 9, minute);

void main() {
  group('start', () {
    test('runs a full cycle: push then pull', () async {
      final env = _Env();
      env.source.edit('e1', _at(1));

      env.engine.start();
      await settle();

      expect(env.api.pushes, hasLength(1));
      expect(env.api.pulls, hasLength(1));
      expect(env.engine.currentStatus, const SyncStatus());
      await env.engine.dispose();
    });

    test('reports the number of pending changes', () async {
      final env = _Env();
      env.source.edit('e1', _at(1));
      final counts = <int>[];
      env.engine.pendingCount.listen(counts.add);

      env.engine.start();
      await settle();

      expect(env.engine.currentPending, 0);
      expect(counts, containsAllInOrder([1, 0]));
      await env.engine.dispose();
    });
  });

  group('push after a change', () {
    test(
      'waits a second after the pending count changes, then pushes only',
      () async {
        final env = _Env();
        env.engine.start();
        await settle();
        env.api.pushes.clear();
        env.api.pulls.clear();

        env.source.edit('e1', _at(1));
        await settle();

        expect(env.api.pushes, isEmpty, reason: 'still debouncing');
        expect(env.scheduler.active.single.delay, const Duration(seconds: 1));
        env.scheduler.fireNext();
        await settle();

        expect(env.api.pushes, hasLength(1));
        expect(
          env.api.pulls,
          isEmpty,
          reason: 'a change pushes, it does not pull',
        );
        await env.engine.dispose();
      },
    );

    test('several changes within the debounce make one push', () async {
      final env = _Env();
      env.engine.start();
      await settle();
      env.api.pushes.clear();

      env.source.edit('e1', _at(1));
      await settle();
      env.source.edit('e2', _at(2));
      await settle();

      expect(
        env.scheduler.active,
        hasLength(1),
        reason: 'the first timer was replaced',
      );
      env.scheduler.fireNext();
      await settle();

      expect(env.api.pushes, hasLength(1));
      expect(env.api.pushes.single['entries'], hasLength(2));
      await env.engine.dispose();
    });

    test('a change during a running cycle is pushed right after it', () async {
      final env = _Env();
      final release = Completer<void>();
      env.api.onPull = (cursor, from) async {
        await release.future;
        return ApiOk(
          PullPage(changes: const {}, nextCursor: cursor, hasMore: false),
        );
      };
      env.engine.start();
      await settle();

      env.source.edit('e1', _at(1));
      await settle();
      env.scheduler
          .fireNext(); // debounce fires while the pull is still running
      await settle();
      expect(env.api.pushes, isEmpty);

      release.complete();
      await settle();

      expect(env.api.pushes, hasLength(1));
      await env.engine.dispose();
    });
  });

  group('single flight', () {
    test('syncNow during a running cycle joins it', () async {
      final env = _Env();
      final release = Completer<void>();
      env.api.onPull = (cursor, from) async {
        await release.future;
        return ApiOk(
          PullPage(changes: const {}, nextCursor: cursor, hasMore: false),
        );
      };

      final first = env.engine.syncNow();
      final second = env.engine.syncNow();
      await settle();
      expect(env.engine.currentStatus.syncing, isTrue);
      release.complete();

      expect(await first, SyncOutcome.ok);
      expect(await second, SyncOutcome.ok);
      expect(env.api.pulls, hasLength(1));
      await env.engine.dispose();
    });

    test('a request after the cycle starts a new one', () async {
      final env = _Env();

      await env.engine.syncNow();
      await env.engine.syncNow();

      expect(env.api.pulls, hasLength(2));
      await env.engine.dispose();
    });
  });

  group('retry', () {
    test(
      'a failed cycle is retried after 2, 4, 8, 16, 20, 20 seconds',
      () async {
        final env = _Env();
        env.api.onPull = (c, f) async => const ApiOffline();

        await env.engine.syncNow();
        final delays = <Duration>[];
        for (var i = 0; i < 6; i++) {
          delays.add(env.scheduler.active.single.delay);
          env.scheduler.fireNext();
          await settle();
        }

        expect(delays.map((d) => d.inSeconds), [2, 4, 8, 16, 20, 20]);
        expect(env.engine.currentStatus.problem, SyncOutcome.offline);
        await env.engine.dispose();
      },
    );

    test(
      'a success after failures resets the backoff and clears the problem',
      () async {
        final env = _Env();
        var failing = true;
        env.api.onPull = (c, f) async => failing
            ? const ApiOffline()
            : ApiOk(PullPage(changes: const {}, nextCursor: c, hasMore: false));
        await env.engine.syncNow();
        env.scheduler.fireNext(); // 2 s retry fails again
        await settle();
        expect(env.scheduler.active.single.delay, const Duration(seconds: 4));

        failing = false;
        env.scheduler.fireNext();
        await settle();

        expect(env.engine.currentStatus, const SyncStatus());
        expect(env.scheduler.active, isEmpty);

        failing = true;
        await env.engine.syncNow();
        expect(env.scheduler.active.single.delay, const Duration(seconds: 2));
        await env.engine.dispose();
      },
    );

    test('nothing is retried in the background', () async {
      final env = _Env();
      env.api.onPull = (c, f) async => const ApiOffline();
      env.engine.setForeground(foreground: false);

      await env.engine.syncNow();

      expect(env.scheduler.active, isEmpty);
      await env.engine.dispose();
    });

    test(
      'going to the background cancels a waiting retry and coming back syncs',
      () async {
        final env = _Env();
        var online = false;
        env.api.onPull = (c, f) async => online
            ? ApiOk(PullPage(changes: const {}, nextCursor: c, hasMore: false))
            : const ApiOffline();
        await env.engine.syncNow();
        expect(env.scheduler.active, hasLength(1));

        env.engine.setForeground(foreground: false);
        expect(env.scheduler.active, isEmpty);
        online = true;
        env.engine.setForeground(foreground: true);
        await settle();

        expect(env.engine.currentStatus, const SyncStatus());
        await env.engine.dispose();
      },
    );

    test('a 401 stops retries and pushes (D-77)', () async {
      final env = _Env();
      env.api.onPush = (_) async => const ApiUnauthorized();
      env.source.edit('e1', _at(1));

      await env.engine.syncNow();
      env.source.edit('e2', _at(2));
      await settle();

      expect(env.engine.currentStatus.problem, SyncOutcome.unauthorized);
      expect(env.scheduler.active, isEmpty);
      await env.engine.dispose();
    });

    test(
      'an account deleted on the server stops retries like a 401 (FR-016)',
      () async {
        final env = _Env();
        env.api.onPush = (_) async => const ApiAccountDeleted();
        env.source.edit('e1', _at(1));

        await env.engine.syncNow();
        env.source.edit('e2', _at(2));
        await settle();

        expect(env.engine.currentStatus.problem, SyncOutcome.accountDeleted);
        expect(env.scheduler.active, isEmpty);
        await env.engine.dispose();
      },
    );

    test('a failing push is retried as a full cycle', () async {
      final env = _Env();
      var calls = 0;
      env.api.onPush = (_) async => ++calls == 1
          ? const ApiFailed()
          : const ApiOk(PushResponse(rejected: [], versions: {}));
      env.engine.start();
      await settle();
      env.source.edit('e1', _at(1));
      await settle();
      env.scheduler.fireNext(); // debounce -> push fails
      await settle();
      expect(env.engine.currentStatus.problem, SyncOutcome.failed);

      env.scheduler.fireNext(); // retry
      await settle();

      expect(env.engine.currentStatus, const SyncStatus());
      expect(env.source.pendingNow, 0);
      await env.engine.dispose();
    });
  });

  group('lifecycle', () {
    test('coming back to the foreground runs a cycle', () async {
      final env = _Env();
      env.engine.setForeground(foreground: false);

      env.engine.setForeground(foreground: true);
      await settle();

      expect(env.api.pulls, hasLength(1));
      await env.engine.dispose();
    });

    test('dispose cancels timers and stops listening', () async {
      final env = _Env();
      env.engine.start();
      await settle();
      env.source.edit('e1', _at(1));
      await settle();
      final timer = env.scheduler.active.single;

      await env.engine.dispose();

      expect(timer.cancelled, isTrue);
    });
  });

  group('backfill', () {
    test(
      'starts after a successful cycle while the history is incomplete',
      () async {
        final env = _Env(
          state: SyncState(
            initialPullDone: true,
            historyFrom: const LocalDate(2026, 12, 4),
          ),
        );
        env.api.onEntries = (from, to, after) async => const ApiOk(
          EntriesPage(items: [], nextAfter: null, hasOlder: false),
        );

        await env.engine.syncNow();
        await settle();

        expect(env.api.entryCalls, hasLength(1));
        expect(env.store.state.historyComplete, isTrue);
        await env.engine.dispose();
      },
    );

    test(
      'a backfill that throws is retried and may start again (R7)',
      () async {
        final env = _Env(
          state: SyncState(
            initialPullDone: true,
            historyFrom: const LocalDate(2026, 12, 4),
          ),
        );
        env.api.onEntries = (from, to, after) async => throw StateError('disk');

        await env.engine.syncNow();
        await settle();

        expect(env.api.entryCalls, hasLength(1));
        expect(env.scheduler.timers, hasLength(1));
        expect(env.store.state.historyComplete, isFalse);

        env.api.onEntries = (from, to, after) async => const ApiOk(
          EntriesPage(items: [], nextAfter: null, hasOlder: false),
        );
        env.scheduler.timers.single.fire();
        await settle();

        expect(env.api.entryCalls, hasLength(2));
        expect(env.store.state.historyComplete, isTrue);
        await env.engine.dispose();
      },
    );

    test('is not started after a failed cycle', () async {
      final env = _Env(
        state: SyncState(
          initialPullDone: true,
          historyFrom: const LocalDate(2026, 12, 4),
        ),
      );
      env.api.onPull = (c, f) async => const ApiOffline();

      await env.engine.syncNow();
      await settle();

      expect(env.api.entryCalls, isEmpty);
      await env.engine.dispose();
    });
  });
}
