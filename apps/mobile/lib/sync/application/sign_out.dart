import 'sync_outcome.dart';
import 'sync_source.dart';
import 'sync_state_store.dart';

/// Runs a sync cycle now, or joins the one that is running. The engine implements it.
abstract interface class SyncRunner {
  Future<SyncOutcome> syncNow();
}

/// The first step of a manual sign-out: tries to send everything, then says how many changes are still
/// unsent, so the caller can warn the user before the local data is wiped (FR-013, UF sign-out).
class PrepareSignOut {
  const PrepareSignOut({required this._runner, required this._sources});

  final SyncRunner _runner;
  final List<SyncSource> _sources;

  Future<int> call() async {
    await _runner.syncNow();
    var pending = 0;
    for (final source in _sources) {
      pending += (await source.pendingKeys()).length;
    }
    return pending;
  }
}

/// The second step of a manual sign-out: deletes every local row of the user and the sync state, in one
/// transaction (BR-001). Signing in again works like a new device.
class WipeUserData {
  const WipeUserData({required this._sources, required this._state});

  final List<SyncSource> _sources;
  final SyncStateStore _state;

  Future<void> call() => _state.atomically(() async {
    for (final source in _sources) {
      await source.clear();
    }
    await _state.clear();
  });
}
