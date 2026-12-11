import '../../kernel/clock.dart';
import '../../kernel/limits/limits.dart';
import 'apply_remote.dart';
import 'initial_pull.dart';
import 'pull_pages.dart';
import 'sync_api.dart';
import 'sync_outcome.dart';
import 'sync_source.dart';
import 'sync_state_store.dart';

/// One sync cycle (FR-013): push every pending change in batches of 500, then pull what the server has.
/// The first cycle of an account does the first pull instead of a plain pull.
class RunSyncCycle {
  const RunSyncCycle({
    required this._sources,
    required this._api,
    required this._state,
    required this._clock,
    required this._initialPull,
    required this._pull,
  });

  final List<SyncSource> _sources;
  final SyncApi _api;
  final SyncStateStore _state;
  final Clock _clock;
  final InitialPull _initialPull;
  final PullPages _pull;

  /// Push, then pull. A failed push stops the cycle: the pull would fail the same way.
  Future<SyncOutcome> call() async {
    final pushed = await push();
    if (!pushed.isOk) return pushed;
    final pulled = await _initialPull.isNeeded()
        ? await _initialPull()
        : await _pull();
    if (!pulled.isOk) return pulled;
    await _state.save((await _state.load()).copyWith(lastSyncAt: _clock.now()));
    return SyncOutcome.ok;
  }

  /// Sends the pending changes and nothing else. Batches go until nothing pending is left; a change
  /// that is still pending after it was sent (edited meanwhile) is sent in the next batch, but the same
  /// version never twice in one run.
  Future<SyncOutcome> push() async {
    final sent = <String>{};
    var rejected = 0;
    var pushedAny = false;
    while (true) {
      final batch = await _collect(sent);
      if (batch.isEmpty) break;
      pushedAny = true;
      final result = await _api.push({
        for (final entry in batch.entries)
          entry.key.collection: [for (final r in entry.value) r.json],
      });
      switch (result) {
        case ApiOk(:final value):
          rejected += await _state.atomically(() => _apply(batch, value));
        default:
          return outcomeOfFailure(result);
      }
    }
    if (pushedAny) {
      await _state.save((await _state.load()).copyWith(failedCount: rejected));
    }
    return SyncOutcome.ok;
  }

  /// The next batch: up to 500 pending records over all sources. Records already sent in this run are
  /// left out.
  Future<Map<SyncSource, List<SyncRecord>>> _collect(Set<String> sent) async {
    final batch = <SyncSource, List<SyncRecord>>{};
    var room = Limits.syncPushMax;
    for (final source in _sources) {
      if (room == 0) break;
      final fresh = [
        for (final r in await source.pending(room))
          if (sent.add(_id(source, r))) r,
      ];
      if (fresh.isEmpty) continue;
      batch[source] = fresh;
      room -= fresh.length;
    }
    return batch;
  }

  String _id(SyncSource source, SyncRecord r) =>
      '${source.collection}/${r.key}/${r.updatedAt.microsecondsSinceEpoch}';

  /// Settles the records of a pushed batch and returns how many the server refused.
  ///
  /// An accepted record is marked synced. A refused one is dropped, unless the server sent its own
  /// version, which then replaces the local row. A version for a row that has changed again since it was
  /// sent is not applied: the newer change goes in the next push.
  Future<int> _apply(
    Map<SyncSource, List<SyncRecord>> batch,
    PushResponse response,
  ) async {
    final refused = {
      for (final r in response.rejected) '${r.collection}/${r.key}',
    };
    for (final MapEntry(key: source, value: records) in batch.entries) {
      final withVersion = {
        for (final json
            in response.versions[source.collection] ??
                const <Map<String, Object?>>[])
          ?source.keyOf(json),
      };
      for (final r in records) {
        final isRefused = refused.contains('${source.collection}/${r.key}');
        if (isRefused && !withVersion.contains(r.key)) {
          await source.discard(r.key);
        } else {
          await source.markSynced(r.key, r.updatedAt);
        }
      }
    }
    for (final source in _sources) {
      await applyRows(
        source,
        response.versions[source.collection] ?? const <Map<String, Object?>>[],
      );
    }
    return response.rejected.length;
  }
}
