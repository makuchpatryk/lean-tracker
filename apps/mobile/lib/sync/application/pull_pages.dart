import 'apply_remote.dart';
import 'sync_api.dart';
import 'sync_outcome.dart';
import 'sync_source.dart';
import 'sync_state_store.dart';

/// Pulls pages from the server until it has no more. Each page is applied together with its cursor in one
/// transaction, so a run stopped halfway (the app is killed) continues from the last page and applies the
/// rest again without harm (FR-013).
class PullPages {
  const PullPages({
    required this._sources,
    required this._api,
    required this._state,
  });

  final List<SyncSource> _sources;
  final SyncApi _api;
  final SyncStateStore _state;

  /// Pulls from the saved cursor. [entriesFrom] is an ISO date that limits diary entries to that day
  /// and later; null asks for everything.
  Future<SyncOutcome> call({String? entriesFrom}) async {
    while (true) {
      final cursor = (await _state.load()).cursor;
      final result = await _api.pull(cursor: cursor, entriesFrom: entriesFrom);
      switch (result) {
        case ApiOk(:final value):
          await _state.atomically(() async {
            await applyChanges(_sources, value.changes);
            await _state.save(
              (await _state.load()).copyWith(cursor: value.nextCursor),
            );
          });
          if (!value.hasMore) return SyncOutcome.ok;
        default:
          return outcomeOfFailure(result);
      }
    }
  }
}
