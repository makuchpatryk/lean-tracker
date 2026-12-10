import '../../kernel/clock.dart';
import '../../kernel/local_date.dart';
import '../domain/history.dart';
import 'pull_pages.dart';
import 'sync_outcome.dart';
import 'sync_state_store.dart';

/// The first pull of an account on this device (FR-013, BR-004). A new device asks for the last 7 days
/// and the rest of the data, and the backfill brings the older history later. A device updated to M6
/// asks for everything with no date window, after its own history has been pushed (D-77).
class InitialPull {
  const InitialPull({
    required this._state,
    required this._pull,
    required this._clock,
  });

  final SyncStateStore _state;
  final PullPages _pull;
  final Clock _clock;

  /// Whether the first pull is still to be done.
  Future<bool> isNeeded() async {
    final state = await _state.load();
    return !state.initialPullDone || state.fullPullPending;
  }

  Future<SyncOutcome> call() async {
    final start = await _state.load();
    final full = start.fullPullPending;
    final window = initialWindowStart(LocalDate.of(_clock.now()));
    final outcome = await _pull(entriesFrom: full ? null : window.toIso());
    if (!outcome.isOk) return outcome;
    final state = await _state.load();
    await _state.save(
      full
          ? state.copyWith(
              fullPullPending: false,
              historyComplete: true,
              initialPullDone: true,
            )
          : state.copyWith(historyFrom: window, initialPullDone: true),
    );
    return SyncOutcome.ok;
  }
}
