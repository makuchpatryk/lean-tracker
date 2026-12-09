import '../diary/diary.dart';
import '../kernel/local_date.dart';
import '../summary/summary.dart';

/// Where the diary and the summary module meet. Neither imports the other (ARCHITECTURE AD3): the
/// composition root converts between their types.

/// The summary's [WeekEntries] port over the diary's [EntryRepository]: one range query for the 7 days.
class DiaryWeekEntries implements WeekEntries {
  const DiaryWeekEntries(this._repository);

  final EntryRepository _repository;

  @override
  Stream<List<EntryIntake>> watch(LocalDate from, LocalDate to) => _repository
      .watchRange(from, to)
      .map(
        (entries) => [
          for (final entry in entries)
            EntryIntake(
              date: entry.entryDate,
              kcal: entry.nutrition.kcal,
              protein: entry.nutrition.protein,
              fat: entry.nutrition.fat,
              carbs: entry.nutrition.carbs,
            ),
        ],
      );
}

/// The diary's goals as the summary declares them, or null while the goals are not known.
WeekGoals? weekGoalsOf(DailyGoals? goals) => goals == null
    ? null
    : WeekGoals(
        kcal: goals.kcal,
        protein: goals.protein,
        fat: goals.fat,
        carbs: goals.carbs,
      );
