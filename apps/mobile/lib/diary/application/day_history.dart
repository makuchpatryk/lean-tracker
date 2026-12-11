import '../../kernel/local_date.dart';

/// Whether a day of the Diary is on the device.
enum DayHistoryStatus {
  available,

  /// The day is not on the device and could not be fetched (FR-013). The Diary shows a message
  /// instead of rows and sums: a partial total would be wrong.
  offlineMissing,
}

/// Makes sure a day is on the device before the Diary shows it. Declared here, implemented by `app/`
/// with the sync module (ARCHITECTURE AD3, AD4): the Diary does not know it is synced.
abstract interface class DayHistory {
  Future<DayHistoryStatus> ensureDay(LocalDate date);
}
