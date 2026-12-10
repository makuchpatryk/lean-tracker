import '../../kernel/local_date.dart';
import 'sync_state.dart';

/// A new device starts with this many days, today included (BR-004: the last 7 days).
const initialWindowDays = 7;

/// History older than the first window is fetched back in batches of this many days.
const historyBatchDays = 30;

/// The first day of the window the first pull asks for: [today] and the six days before it.
LocalDate initialWindowStart(LocalDate today) =>
    today.addDays(-(initialWindowDays - 1));

/// Whether [date] is on the device in full, so a screen may show it offline without partial sums (FR-013).
/// It is, when the account's history is complete, when the day is inside what the first pull and the
/// backfill brought, or when it was fetched on demand. What decides is this rule, never whether some
/// rows of the day happen to be there: a pull can bring a single changed entry of an old day.
bool isDayLocal(LocalDate date, SyncState state, Set<LocalDate> fetchedDays) {
  if (state.historyComplete) return true;
  final from = state.historyFrom;
  if (from != null && date.compareTo(from) >= 0) return true;
  return fetchedDays.contains(date);
}

/// A range of days to fetch from `/v1/sync/entries`, both ends included.
final class HistoryBatch {
  const HistoryBatch(this.from, this.to);

  final LocalDate from;
  final LocalDate to;

  @override
  bool operator ==(Object other) =>
      other is HistoryBatch && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'HistoryBatch($from..$to)';
}

/// The next batch of the backfill: the [historyBatchDays] days before `historyFrom`. Null when there is
/// nothing to fetch: the history is complete, or the first pull has not set `historyFrom` yet.
HistoryBatch? nextHistoryBatch(SyncState state) {
  final from = state.historyFrom;
  if (state.historyComplete || from == null) return null;
  final to = from.addDays(-1);
  return HistoryBatch(to.addDays(-(historyBatchDays - 1)), to);
}
