import '../../kernel/clock.dart';
import '../../kernel/local_date.dart';
import '../domain/week_summary.dart';

/// Where the summary reads the entries of a range of days. Declared here because the summary must not
/// import the diary (AD3); `app/` plugs in an adapter over the diary's repository.
abstract interface class WeekEntries {
  /// The live entries of the days from [from] to [to], both included. Emits again after every change.
  Stream<List<EntryIntake>> watch(LocalDate from, LocalDate to);
}

/// Follows the last 7 days against the goals (FR-011, BR-015): today and the 6 days before it, from the
/// clock and the device's local date (BR-004), whatever day the Diary shows.
class WatchWeekSummary {
  const WatchWeekSummary(this._entries, this._clock);

  final WeekEntries _entries;
  final Clock _clock;

  Stream<WeekSummary> call(WeekGoals goals) {
    final today = LocalDate.of(_clock.now());
    final from = today.addDays(1 - summaryDays);
    return _entries
        .watch(from, today)
        .map(
          (entries) =>
              WeekSummary.of(lastDay: today, entries: entries, goals: goals),
        );
  }
}

/// Whether the days of a range are on the device.
enum WeekHistoryStatus {
  available,

  /// Some day is not on the device and could not be fetched (FR-013): the chart gives way to a message,
  /// since totals of the days that happen to be here would be wrong.
  offlineMissing,
}

/// Makes sure the days of a range are on the device before the summary shows them. Declared here
/// because the summary must not import sync (AD3, AD4); `app/` plugs in an adapter.
abstract interface class WeekHistory {
  Future<WeekHistoryStatus> ensureRange(LocalDate from, LocalDate to);
}
