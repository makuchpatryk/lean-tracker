import 'package:lean_tracker/kernel/clock.dart';
import 'package:lean_tracker/sync/application/backfill_history.dart';
import 'package:lean_tracker/sync/application/initial_pull.dart';
import 'package:lean_tracker/sync/application/pull_pages.dart';
import 'package:lean_tracker/sync/application/run_sync_cycle.dart';
import 'package:lean_tracker/sync/application/sync_engine.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

import 'application/fakes.dart';

/// A real [SyncEngine] over fake sources, api, state store and scheduler: what a widget test needs to
/// see the indicator and the Settings section react to a cycle, with no real timers.
class EngineHarness {
  EngineHarness({
    SyncState state = const SyncState(initialPullDone: true),
    Clock? clock,
  }) : store = FakeStateStore(state) {
    final sources = [entries];
    final now = clock ?? FixedClock(DateTime.utc(2026, 12, 10, 12));
    final pull = PullPages(sources: sources, api: api, state: store);
    engine = SyncEngine(
      sources: sources,
      cycle: RunSyncCycle(
        sources: sources,
        api: api,
        state: store,
        clock: now,
        initialPull: InitialPull(state: store, pull: pull, clock: now),
        pull: pull,
      ),
      backfill: BackfillHistory(sources: sources, api: api, state: store),
      scheduler: scheduler,
    );
  }

  final entries = FakeSource('entries');
  final api = FakeApi();
  final scheduler = FakeScheduler();
  final FakeStateStore store;
  late final SyncEngine engine;
}
