import '../../kernel/local_date.dart';
import '../domain/history.dart';
import 'apply_remote.dart';
import 'sync_api.dart';
import 'sync_source.dart';
import 'sync_state_store.dart';

/// Whether the days a screen asks for are on the device.
enum DayAvailability {
  available,

  /// Some day is not on the device and could not be fetched: show "no connection" instead of rows and
  /// sums, never partial totals (FR-013).
  offlineMissing,
}

/// Makes sure a range of days is on the device before a screen shows it. A day older than the first
/// window and not yet backfilled is fetched from `/v1/sync/entries` and remembered (FR-013).
class EnsureDays {
  const EnsureDays({
    required this._sources,
    required this._api,
    required this._state,
  });

  final List<SyncSource> _sources;
  final SyncApi _api;
  final SyncStateStore _state;

  Future<DayAvailability> call(LocalDate from, LocalDate to) async {
    final state = await _state.load();
    final fetched = await _state.fetchedDays(from, to);
    final missing = [
      for (var d = from; d.compareTo(to) <= 0; d = d.addDays(1))
        if (!isDayLocal(d, state, fetched)) d,
    ];
    if (missing.isEmpty) return DayAvailability.available;
    final entries = _sources.where((s) => s.collection == entriesCollection);
    if (entries.isEmpty) return DayAvailability.offlineMissing;

    final first = missing.first;
    final last = missing.last;
    String? after;
    do {
      final result = await _api.entries(
        from: first.toIso(),
        to: last.toIso(),
        after: after,
      );
      switch (result) {
        case ApiOk(:final value):
          await _state.atomically(() => applyRows(entries.first, value.items));
          after = value.nextAfter;
        default:
          return DayAvailability.offlineMissing;
      }
    } while (after != null);
    await _state.addFetchedDays(first, last);
    return DayAvailability.available;
  }
}
