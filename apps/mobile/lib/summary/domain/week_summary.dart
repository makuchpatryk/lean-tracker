import '../../kernel/local_date.dart';

/// How many days the weekly summary covers: today and the 6 days before it (BR-015).
const summaryDays = 7;

/// The nutrition of one logged entry on a day. The summary declares its own shape (AD3); `app/` maps the
/// diary's entries to it.
final class EntryIntake {
  const EntryIntake({
    required this.date,
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  final LocalDate date;
  final double kcal;
  final double protein;
  final double fat;
  final double carbs;
}

/// The four daily goals as the summary needs them (AD3); `app/` maps the settings module's goals to it.
final class WeekGoals {
  const WeekGoals({
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  final int kcal;
  final int protein;
  final int fat;
  final int carbs;

  @override
  bool operator ==(Object other) =>
      other is WeekGoals &&
      other.kcal == kcal &&
      other.protein == protein &&
      other.fat == fat &&
      other.carbs == carbs;

  @override
  int get hashCode => Object.hash(kcal, protein, fat, carbs);
}

/// One day of the summary. A day without entries is all zeros and [hasEntries] is false.
final class DaySummary {
  const DaySummary({
    required this.date,
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
    required this.hasEntries,
  });

  final LocalDate date;
  final double kcal;
  final double protein;
  final double fat;
  final double carbs;
  final bool hasEntries;
}

/// Mean daily kcal and macros over the days that have entries.
final class WeekAverage {
  const WeekAverage({
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  final double kcal;
  final double protein;
  final double fat;
  final double carbs;
}

/// Seven days ending on [lastDay], their goals and averages (BR-015, FR-011).
final class WeekSummary {
  const WeekSummary({
    required this.days,
    required this.goals,
    required this.average,
  });

  /// Sums [entries] per day for the [summaryDays] days that end on [lastDay], oldest first. Entries
  /// outside that range are ignored. A day without entries counts as 0 in the chart and is left out of
  /// the average (BR-015); with no entries at all [average] is null and the UI shows "—".
  factory WeekSummary.of({
    required LocalDate lastDay,
    required List<EntryIntake> entries,
    required WeekGoals goals,
  }) {
    final days = <DaySummary>[];
    for (var offset = summaryDays - 1; offset >= 0; offset--) {
      final date = lastDay.addDays(-offset);
      final ofDay = [
        for (final entry in entries)
          if (entry.date == date) entry,
      ];
      days.add(
        DaySummary(
          date: date,
          kcal: ofDay.fold(0.0, (sum, e) => sum + e.kcal),
          protein: ofDay.fold(0.0, (sum, e) => sum + e.protein),
          fat: ofDay.fold(0.0, (sum, e) => sum + e.fat),
          carbs: ofDay.fold(0.0, (sum, e) => sum + e.carbs),
          hasEntries: ofDay.isNotEmpty,
        ),
      );
    }
    final logged = [
      for (final day in days)
        if (day.hasEntries) day,
    ];
    double mean(double Function(DaySummary day) value) =>
        logged.fold(0.0, (sum, day) => sum + value(day)) / logged.length;
    return WeekSummary(
      days: days,
      goals: goals,
      average: logged.isEmpty
          ? null
          : WeekAverage(
              kcal: mean((d) => d.kcal),
              protein: mean((d) => d.protein),
              fat: mean((d) => d.fat),
              carbs: mean((d) => d.carbs),
            ),
    );
  }

  final List<DaySummary> days;
  final WeekGoals goals;

  /// Null when no day has entries.
  final WeekAverage? average;
}
