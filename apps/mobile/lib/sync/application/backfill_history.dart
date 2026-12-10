import '../domain/history.dart';
import 'apply_remote.dart';
import 'sync_api.dart';
import 'sync_outcome.dart';
import 'sync_source.dart';
import 'sync_state_store.dart';

/// Brings the diary history older than the first window to the device, 30 days at a time, newest
/// batch first, until the server has no older entries (FR-013). It works only while the app is open
/// and continues from `historyFrom` the next time.
class BackfillHistory {
  const BackfillHistory({
    required this._sources,
    required this._api,
    required this._state,
  });

  final List<SyncSource> _sources;
  final SyncApi _api;
  final SyncStateStore _state;

  /// Fetches batches until the history is complete, a call fails or [isCancelled] says stop. A device
  /// that has not done its first pull yet has nothing to backfill from.
  Future<SyncOutcome> call({bool Function()? isCancelled}) async {
    final entries = _sources.where((s) => s.collection == entriesCollection);
    if (entries.isEmpty) return SyncOutcome.ok;
    while (!(isCancelled?.call() ?? false)) {
      final state = await _state.load();
      final batch = state.initialPullDone ? nextHistoryBatch(state) : null;
      if (batch == null) return SyncOutcome.ok;
      String? after;
      var hasOlder = false;
      do {
        final result = await _api.entries(
          from: batch.from.toIso(),
          to: batch.to.toIso(),
          after: after,
        );
        switch (result) {
          case ApiOk(:final value):
            await _state.atomically(
              () => applyRows(entries.first, value.items),
            );
            after = value.nextAfter;
            hasOlder = value.hasOlder;
          default:
            return outcomeOfFailure(result);
        }
      } while (after != null);
      await _state.save(
        (await _state.load()).copyWith(
          historyFrom: batch.from,
          historyComplete: !hasOlder,
        ),
      );
    }
    return SyncOutcome.ok;
  }
}
