import '../diary/diary.dart';
import '../kernel/local_date.dart';
import '../summary/summary.dart';
import '../sync/sync.dart';

/// Where the diary, the summary and sync meet. None imports another (ARCHITECTURE AD3, AD4): the
/// composition root converts between their types.

/// The diary's [DayHistory] port over sync's [EnsureDays].
class EnsureDaysDayHistory implements DayHistory {
  const EnsureDaysDayHistory(this._ensureDays);

  final EnsureDays _ensureDays;

  @override
  Future<DayHistoryStatus> ensureDay(LocalDate date) async =>
      switch (await _ensureDays(date, date)) {
        DayAvailability.available => DayHistoryStatus.available,
        DayAvailability.offlineMissing => DayHistoryStatus.offlineMissing,
      };
}

/// The summary's [WeekHistory] port over sync's [EnsureDays].
class EnsureDaysWeekHistory implements WeekHistory {
  const EnsureDaysWeekHistory(this._ensureDays);

  final EnsureDays _ensureDays;

  @override
  Future<WeekHistoryStatus> ensureRange(LocalDate from, LocalDate to) async =>
      switch (await _ensureDays(from, to)) {
        DayAvailability.available => WeekHistoryStatus.available,
        DayAvailability.offlineMissing => WeekHistoryStatus.offlineMissing,
      };
}

/// Stands in while nobody is signed in: every day counts as available, so nothing blocks a screen that
/// is still on its way out.
class SignedOutHistory implements DayHistory, WeekHistory {
  const SignedOutHistory();

  @override
  Future<DayHistoryStatus> ensureDay(LocalDate date) async =>
      DayHistoryStatus.available;

  @override
  Future<WeekHistoryStatus> ensureRange(LocalDate from, LocalDate to) async =>
      WeekHistoryStatus.available;
}
