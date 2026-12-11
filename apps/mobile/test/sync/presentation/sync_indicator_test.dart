import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/sync/sync.dart';

import '../engine_harness.dart';

void main() {
  late EngineHarness harness;
  late ProviderContainer container;

  /// Runs the first cycle of the engine on [harness], then reads the indicator. The cycle runs before
  /// the providers listen, so they start from the settled status and pending count.
  Future<SyncIndicator> indicator() async {
    harness.engine.start();
    await harness.engine.syncNow();
    await pumpEventQueue();
    container = ProviderContainer(
      overrides: [
        syncEngineProvider.overrideWithValue(harness.engine),
        syncStateStoreProvider.overrideWithValue(harness.store),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await harness.engine.dispose();
    });
    container.listen(syncIndicatorProvider, (_, _) {});
    await pumpEventQueue();
    return container.read(syncIndicatorProvider);
  }

  void pending(int count) {
    for (var i = 0; i < count; i++) {
      harness.entries.edit('e$i', DateTime.utc(2026, 12, 10, 9, i));
    }
  }

  setUp(() => harness = EngineHarness());

  test('an expired session is an error even while changes wait', () async {
    pending(2);
    harness.api.onPush = (_) async => const ApiUnauthorized();

    expect(await indicator(), SyncIndicator.error);
  });

  test('a server failure is an error', () async {
    pending(1);
    harness.api.onPush = (_) async => const ApiFailed();

    expect(await indicator(), SyncIndicator.error);
  });

  test('offline with changes waiting is a dot, not an error', () async {
    pending(1);
    harness.api.onPush = (_) async => const ApiOffline();

    expect(await indicator(), SyncIndicator.pending);
  });

  test('offline with nothing to send shows nothing', () async {
    harness.api.onPull = (_, _) async => const ApiOffline();

    expect(await indicator(), SyncIndicator.none);
  });

  test(
    'changes the server refused are an error with nothing pending',
    () async {
      harness = EngineHarness(
        state: const SyncState(initialPullDone: true, failedCount: 1),
      );

      expect(await indicator(), SyncIndicator.error);
    },
  );

  test('everything sent shows nothing', () async {
    expect(await indicator(), SyncIndicator.none);
  });
}
