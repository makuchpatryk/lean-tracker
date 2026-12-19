import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/sync/application/initial_pull.dart';
import 'package:lean_tracker/sync/application/pull_pages.dart';
import 'package:lean_tracker/sync/application/run_sync_cycle.dart';
import 'package:lean_tracker/sync/application/sync_api.dart';
import 'package:lean_tracker/sync/application/sync_outcome.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

import 'fakes.dart';

final _now = DateTime.utc(2026, 12, 10, 12);

class _Env {
  _Env({SyncState state = const SyncState(initialPullDone: true)})
    : store = FakeStateStore(state) {
    final sources = [entries, products];
    final pull = PullPages(sources: sources, api: api, state: store);
    cycle = RunSyncCycle(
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
    );
  }

  final entries = FakeSource('entries');
  final products = FakeSource('products');
  final api = FakeApi();
  final FakeStateStore store;
  late final RunSyncCycle cycle;
}

DateTime _at(int minute) => DateTime.utc(2026, 12, 10, 9, minute);

PullPage _page(
  int next, {
  bool more = false,
  Map<String, List<Json>> changes = const {},
}) => PullPage(changes: changes, nextCursor: next, hasMore: more);

void main() {
  group('push', () {
    test(
      'sends pending changes of every collection and marks them synced',
      () async {
        final env = _Env();
        env.entries.edit('e1', _at(1));
        env.products.edit('p1', _at(2));

        final outcome = await env.cycle();

        expect(outcome, SyncOutcome.ok);
        expect(env.api.pushes, hasLength(1));
        expect(
          env.api.pushes.single.keys,
          containsAll(['entries', 'products']),
        );
        expect(env.entries.pendingNow, 0);
        expect(env.products.pendingNow, 0);
      },
    );

    test('sends nothing when nothing is pending', () async {
      final env = _Env();

      await env.cycle();

      expect(env.api.pushes, isEmpty);
    });

    test('splits a large backlog into batches of 500 (FR-013)', () async {
      final env = _Env();
      for (var i = 0; i < 700; i++) {
        env.entries.edit('e$i', _at(i % 50));
      }
      for (var i = 0; i < 300; i++) {
        env.products.edit('p$i', _at(i % 50));
      }

      await env.cycle();

      final sizes = [
        for (final b in env.api.pushes)
          b.values.fold<int>(0, (sum, rows) => sum + rows.length),
      ];
      expect(sizes, [500, 500]);
      expect(env.entries.pendingNow + env.products.pendingNow, 0);
    });

    test(
      'drops a record the server refused without a version and counts it',
      () async {
        final env = _Env();
        env.entries.edit('good', _at(1));
        env.entries.edit('bad', _at(2));
        env.api.onPush = (batch) async => const ApiOk(
          PushResponse(
            rejected: [
              Rejection(collection: 'entries', key: 'bad', code: 'FORBIDDEN'),
            ],
            versions: {},
          ),
        );

        await env.cycle();

        expect(env.entries.discarded, ['bad']);
        expect(env.entries.rows.containsKey('bad'), isFalse);
        expect(env.entries.rows['good']!.pending, isFalse);
        expect(env.store.state.failedCount, 1);
      },
    );

    test(
      'replaces a refused record with the server version when there is one',
      () async {
        final env = _Env();
        env.products.edit('p1', _at(1), note: 'mine');
        env.api.onPush = (batch) async => ApiOk(
          PushResponse(
            rejected: const [
              Rejection(
                collection: 'products',
                key: 'p1',
                code: 'DUPLICATE_BARCODE',
              ),
            ],
            versions: {
              'products': [remote('p1', at: '2026-12-09T08:00:00Z')],
            },
          ),
        );

        await env.cycle();

        expect(env.products.discarded, isEmpty);
        expect(env.products.applied, hasLength(1));
        expect(env.products.rows['p1']!.pending, isFalse);
        expect(env.products.rows['p1']!.json['at'], '2026-12-09T08:00:00Z');
        expect(env.store.state.failedCount, 1);
      },
    );

    test(
      'takes the server version of a record that lost the conflict',
      () async {
        final env = _Env();
        env.entries.edit('e1', _at(1));
        env.api.onPush = (batch) async => ApiOk(
          PushResponse(
            rejected: const [],
            versions: {
              'entries': [remote('e1', at: '2026-12-10T11:00:00Z')],
            },
          ),
        );

        await env.cycle();

        expect(env.entries.rows['e1']!.pending, isFalse);
        expect(env.entries.rows['e1']!.json['at'], '2026-12-10T11:00:00Z');
        expect(env.store.state.failedCount, 0);
      },
    );

    test(
      'a record edited during the push stays pending and its version is not applied',
      () async {
        final env = _Env();
        env.entries.edit('e1', _at(1));
        var first = true;
        env.api.onPush = (batch) async {
          if (!first) {
            return const ApiOk(PushResponse(rejected: [], versions: {}));
          }
          first = false;
          // The user edits the same entry while the request is in flight.
          env.entries.edit('e1', _at(30), note: 'newer');
          return ApiOk(
            PushResponse(
              rejected: const [],
              versions: {
                'entries': [remote('e1', at: '2026-12-10T08:00:00Z')],
              },
            ),
          );
        };

        await env.cycle();

        expect(
          env.entries.rows['e1']!.pending,
          isFalse,
          reason: 'the second push sent the newer edit',
        );
        expect(
          env.api.pushes,
          hasLength(2),
          reason: 'the newer edit goes in the next push',
        );
        expect(env.entries.rows['e1']!.json['note'], 'newer');
      },
    );

    test('does not send the same version twice in one run', () async {
      final env = _Env();
      env.entries.edit('e1', _at(1));
      env.api.onPush = (batch) async {
        // The server says OK but the row was edited meanwhile with the same timestamp: it stays pending.
        env.entries.rows['e1']!.pending = true;
        return const ApiOk(PushResponse(rejected: [], versions: {}));
      };

      await env.cycle();

      expect(env.api.pushes, hasLength(1));
    });

    test('offline stops the cycle before the pull', () async {
      final env = _Env();
      env.entries.edit('e1', _at(1));
      env.api.onPush = (_) async => const ApiOffline();

      final outcome = await env.cycle();

      expect(outcome, SyncOutcome.offline);
      expect(env.api.pulls, isEmpty);
      expect(env.entries.rows['e1']!.pending, isTrue);
    });

    test('a 401 is reported and keeps the changes', () async {
      final env = _Env();
      env.entries.edit('e1', _at(1));
      env.api.onPush = (_) async => const ApiUnauthorized();

      final outcome = await env.cycle();

      expect(outcome, SyncOutcome.unauthorized);
      expect(env.entries.rows['e1']!.pending, isTrue);
    });

    test('a server failure is reported', () async {
      final env = _Env();
      env.entries.edit('e1', _at(1));
      env.api.onPush = (_) async => const ApiFailed();

      expect(await env.cycle(), SyncOutcome.failed);
    });

    test(
      'a cycle without a push leaves the failed count of the earlier one',
      () async {
        final env = _Env(
          state: const SyncState(initialPullDone: true, failedCount: 2),
        );

        await env.cycle();

        expect(env.store.state.failedCount, 2);
      },
    );
  });

  group('pull', () {
    test(
      'a backfill that moves historyFrom meanwhile is not undone (R8)',
      () async {
        final env = _Env();
        env.api.onPull = (cursor, _) async {
          // The backfill finishes a batch while the pull is on its way.
          await env.store.update(
            (s) => s.copyWith(historyFrom: const LocalDate(2026, 11, 1)),
          );
          return ApiOk(_page(9));
        };

        await env.cycle();

        final state = await env.store.load();
        expect(state.cursor, 9);
        expect(state.historyFrom, const LocalDate(2026, 11, 1));
        expect(state.lastSyncAt, _now);
      },
    );

    test('applies the changes of each collection', () async {
      final env = _Env();
      env.api.onPull = (cursor, from) async => ApiOk(
        _page(
          9,
          changes: {
            'entries': [remote('e1')],
            'products': [remote('p1'), remote('p2')],
          },
        ),
      );

      await env.cycle();

      expect(env.entries.applied, hasLength(1));
      expect(env.products.applied, hasLength(2));
      expect(env.store.state.cursor, 9);
    });

    test('skips a row that is pending here (D-77)', () async {
      final env = _Env();
      env.entries.edit('mine', _at(1));
      env.api.onPush = (_) async =>
          const ApiOffline(); // keep it pending: pull alone below
      final pullOnly = PullPages(
        sources: [env.entries],
        api: env.api,
        state: env.store,
      );
      env.api.onPull = (c, f) async => ApiOk(
        _page(
          3,
          changes: {
            'entries': [remote('mine'), remote('theirs')],
          },
        ),
      );

      await pullOnly();

      expect(env.entries.applied.map((r) => r['key']), ['theirs']);
      expect(env.entries.rows['mine']!.pending, isTrue);
    });

    test(
      'follows the cursor page by page and saves it with every page',
      () async {
        final env = _Env();
        env.api.onPull = (cursor, from) async => switch (cursor) {
          0 => ApiOk(
            _page(
              500,
              more: true,
              changes: {
                'entries': [remote('e1')],
              },
            ),
          ),
          500 => ApiOk(
            _page(
              900,
              changes: {
                'entries': [remote('e2')],
              },
            ),
          ),
          _ => ApiOk(_page(cursor)),
        };

        await env.cycle();

        expect(env.api.pulls.map((p) => p.cursor), [0, 500]);
        expect(env.store.state.cursor, 900);
        expect(env.entries.applied, hasLength(2));
      },
    );

    test(
      'a failure on the second page keeps the cursor of the first',
      () async {
        final env = _Env();
        env.api.onPull = (cursor, from) async => cursor == 0
            ? ApiOk(
                _page(
                  500,
                  more: true,
                  changes: {
                    'entries': [remote('e1')],
                  },
                ),
              )
            : const ApiOffline();

        final outcome = await env.cycle();

        expect(outcome, SyncOutcome.offline);
        expect(env.store.state.cursor, 500);
        expect(env.entries.applied, hasLength(1));
      },
    );

    test('applies a page and saves its cursor in one transaction', () async {
      final env = _Env();
      env.api.onPull = (cursor, from) async => ApiOk(
        _page(
          7,
          changes: {
            'entries': [remote('e1')],
          },
        ),
      );

      await env.cycle();

      expect(env.store.transactions, greaterThanOrEqualTo(1));
    });

    test('a row without a key is ignored', () async {
      final env = _Env();
      env.api.onPull = (cursor, from) async => ApiOk(
        _page(
          7,
          changes: {
            'entries': [
              <String, Object?>{'at': 'x'},
            ],
          },
        ),
      );

      await env.cycle();

      expect(env.entries.applied, isEmpty);
    });

    test('records the time of a finished cycle', () async {
      final env = _Env();

      await env.cycle();

      expect(env.store.state.lastSyncAt, _now);
    });

    test('a failed pull does not record a sync time', () async {
      final env = _Env();
      env.api.onPull = (c, f) async => const ApiOffline();

      await env.cycle();

      expect(env.store.state.lastSyncAt, isNull);
    });
  });

  group('first cycle of an account', () {
    test('asks for the last 7 days only', () async {
      final env = _Env(state: const SyncState());

      await env.cycle();

      expect(env.api.pulls.single.entriesFrom, '2026-12-04');
      expect(env.store.state.initialPullDone, isTrue);
      expect(env.store.state.historyFrom, const LocalDate(2026, 12, 4));
    });

    test(
      'after the update to M6 pushes the history first and then pulls without a window',
      () async {
        final env = _Env(
          state: const SyncState(fullPullPending: true, historyComplete: true),
        );
        env.entries.edit('old', _at(1));

        await env.cycle();

        expect(env.api.pushes, hasLength(1));
        expect(env.api.pulls.single.entriesFrom, isNull);
        expect(env.store.state.fullPullPending, isFalse);
        expect(env.store.state.historyComplete, isTrue);
        expect(env.store.state.initialPullDone, isTrue);
      },
    );

    test('later cycles pull without a window', () async {
      final env = _Env();

      await env.cycle();

      expect(env.api.pulls.single.entriesFrom, isNull);
    });

    test('a failed first pull stays to be done again', () async {
      final env = _Env(state: const SyncState());
      env.api.onPull = (c, f) async => const ApiOffline();

      await env.cycle();

      expect(env.store.state.initialPullDone, isFalse);
      expect(env.store.state.historyFrom, isNull);
    });
  });
}
