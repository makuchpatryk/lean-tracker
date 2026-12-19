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

/// The diary's [MealHistory] over sync's [BackfillHistory]: deleting a meal moves every entry of it, so the
/// whole history has to be on the phone. A phone that already has it answers at once, the others fetch
/// what is missing now (R10).
class BackfillMealHistory implements MealHistory {
  const BackfillMealHistory(this._state, this._backfill);

  final SyncStateStore _state;
  final BackfillHistory _backfill;

  @override
  Future<bool> ensureComplete() async {
    if ((await _state.load()).historyComplete) return true;
    final outcome = await _backfill();
    return outcome.isOk && (await _state.load()).historyComplete;
  }
}

/// Stands in while nobody is signed in: no history can be completed, so nothing is deleted.
class SignedOutMealHistory implements MealHistory {
  const SignedOutMealHistory();

  @override
  Future<bool> ensureComplete() async => false;
}
