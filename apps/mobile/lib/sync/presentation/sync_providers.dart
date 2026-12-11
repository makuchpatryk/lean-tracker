import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/sign_out.dart';
import '../application/sync_engine.dart';
import '../application/sync_outcome.dart';
import '../application/sync_state_store.dart';
import '../domain/sync_state.dart';

/// Override points (ARCHITECTURE AD9): `app/` plugs in the engine and the state store of the signed-in
/// user, tests plug in fakes. They are null while nobody is signed in. A provider that is not overridden
/// fails loudly instead of running with a hidden default.
final syncEngineProvider = Provider<SyncEngine?>(
  (ref) => throw UnimplementedError(
    'Override syncEngineProvider in the ProviderScope.',
  ),
);

final syncStateStoreProvider = Provider<SyncStateStore?>(
  (ref) => throw UnimplementedError(
    'Override syncStateStoreProvider in the ProviderScope.',
  ),
);

/// The first step of a manual sign-out: a last sync and the number of unsent changes.
final prepareSignOutProvider = Provider<PrepareSignOut>(
  (ref) => throw UnimplementedError(
    'Override prepareSignOutProvider in the ProviderScope.',
  ),
);

/// The second step of a manual sign-out: deletes the local data of the user.
final wipeUserDataProvider = Provider<WipeUserData>(
  (ref) => throw UnimplementedError(
    'Override wipeUserDataProvider in the ProviderScope.',
  ),
);

/// What the engine is doing, live.
final syncStatusProvider = StreamProvider.autoDispose<SyncStatus>((ref) async* {
  final engine = ref.watch(syncEngineProvider);
  if (engine == null) {
    yield const SyncStatus();
    return;
  }
  yield engine.currentStatus;
  yield* engine.status;
});

/// The number of changes not yet sent, live.
final pendingChangesProvider = StreamProvider.autoDispose<int>((ref) async* {
  final engine = ref.watch(syncEngineProvider);
  if (engine == null) {
    yield 0;
    return;
  }
  yield engine.currentPending;
  yield* engine.pendingCount;
});

/// The saved sync state (last sync, refused changes), live.
final syncStateProvider = StreamProvider.autoDispose<SyncState>((ref) {
  final store = ref.watch(syncStateStoreProvider);
  return store == null ? Stream.value(const SyncState()) : store.watch();
});

/// What the indicator on the Settings tab shows.
enum SyncIndicator {
  /// Everything is sent.
  none,

  /// Changes wait to be sent: a dot. Being offline is this, not an error.
  pending,

  /// A sync problem the user should know about: `!`. The server refused changes, failed, or ended the
  /// session.
  error,
}

/// The indicator of the Settings tab: `!` for a problem, a dot for changes still to send (FR-013).
final syncIndicatorProvider = Provider.autoDispose<SyncIndicator>((ref) {
  final pending = ref.watch(pendingChangesProvider).value ?? 0;
  final problem = ref.watch(syncStatusProvider).value?.problem;
  final failed = ref.watch(syncStateProvider).value?.failedCount ?? 0;
  final isError =
      failed > 0 ||
      problem == SyncOutcome.failed ||
      problem == SyncOutcome.unauthorized ||
      problem == SyncOutcome.accountDeleted;
  if (isError) return SyncIndicator.error;
  return pending > 0 ? SyncIndicator.pending : SyncIndicator.none;
});
