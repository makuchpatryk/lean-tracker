import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/providers.dart';
import 'package:lean_tracker/app/route_guard.dart';
import 'package:lean_tracker/auth/auth.dart';
import 'package:lean_tracker/settings/settings.dart';
import 'package:lean_tracker/sync/sync.dart';

import '../support/fakes.dart';
import '../sync/application/fakes.dart';
import '../sync/engine_harness.dart';

const _goals = Goals(kcal: 2000, protein: 100, fat: 60, carbs: 250);

/// The status the route guard sees, with the goals on the device and the first pull as given.
Future<ProviderContainer> _container({
  GoalsLoad goals = const GoalsMissing(),
  SyncState state = const SyncState(),
  EngineHarness? engine,
}) async {
  final container = ProviderContainer(
    overrides: [
      authGatewayProvider.overrideWithValue(
        FakeAuthGateway(initial: AuthStatus.signedIn),
      ),
      goalsRepositoryProvider.overrideWithValue(
        FakeGoalsRepository(initial: goals),
      ),
      syncEngineProvider.overrideWithValue(engine?.engine),
      syncStateStoreProvider.overrideWithValue(
        engine?.store ?? FakeStateStore(state),
      ),
    ],
  );
  addTearDown(container.dispose);
  // Keep the providers alive and let their streams deliver.
  container.listen(goalsStatusProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

void main() {
  test(
    'goals on the device are saved at once, before any pull (BR-014)',
    () async {
      final container = await _container(goals: const GoalsFound(_goals));

      expect(container.read(goalsStatusProvider), GoalsStatus.saved);
    },
  );

  test(
    'no goals while the first pull has not finished is unknown (BP-006)',
    () async {
      final container = await _container();

      expect(container.read(goalsStatusProvider), GoalsStatus.unknown);
    },
  );

  test('no goals after the first pull finished is missing: the gate', () async {
    final container = await _container(
      state: const SyncState(initialPullDone: true),
    );

    expect(container.read(goalsStatusProvider), GoalsStatus.missing);
  });

  test(
    'a first pull that failed is unavailable, so the start screen offers a retry',
    () async {
      final harness = EngineHarness(state: const SyncState());
      harness.api.onPull = (_, _) async => const ApiOffline();
      final container = await _container(engine: harness);
      addTearDown(harness.engine.dispose);

      await harness.engine.syncNow();
      await pumpEventQueue();

      expect(harness.engine.currentStatus.problem, SyncOutcome.offline);
      expect(container.read(goalsStatusProvider), GoalsStatus.unavailable);
    },
  );

  test('a pull that brings the goals turns the status to saved', () async {
    final goals = FakeGoalsRepository();
    final container = ProviderContainer(
      overrides: [
        authGatewayProvider.overrideWithValue(
          FakeAuthGateway(initial: AuthStatus.signedIn),
        ),
        goalsRepositoryProvider.overrideWithValue(goals),
        syncEngineProvider.overrideWithValue(null),
        syncStateStoreProvider.overrideWithValue(FakeStateStore()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(goalsStatusProvider, (_, _) {});
    await pumpEventQueue();
    expect(container.read(goalsStatusProvider), GoalsStatus.unknown);

    goals.emit(const GoalsFound(_goals));
    await pumpEventQueue();

    expect(container.read(goalsStatusProvider), GoalsStatus.saved);
  });

  test('signed out is unknown whatever the device holds', () async {
    final container = ProviderContainer(
      overrides: [
        authGatewayProvider.overrideWithValue(FakeAuthGateway()),
        goalsRepositoryProvider.overrideWithValue(
          FakeGoalsRepository(initial: const GoalsFound(_goals)),
        ),
        syncEngineProvider.overrideWithValue(null),
        syncStateStoreProvider.overrideWithValue(FakeStateStore()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(goalsStatusProvider, (_, _) {});
    await pumpEventQueue();

    expect(container.read(goalsStatusProvider), GoalsStatus.unknown);
  });
}
