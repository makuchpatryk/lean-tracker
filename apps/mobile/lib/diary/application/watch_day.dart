import '../../kernel/local_date.dart';
import '../domain/day_totals.dart';
import '../domain/diary_entry.dart';
import '../domain/meal.dart';
import '../domain/meal_list.dart';
import 'daily_goals.dart';
import 'entry_repository.dart';

/// One day of the Diary: its entries grouped by meal, with totals against the goals (FR-003).
final class DiaryDay {
  const DiaryDay({
    required this.date,
    required this.goals,
    required this.meals,
    required this.entriesByMeal,
    required this.totals,
  });

  final LocalDate date;
  final DailyGoals goals;

  /// The user's meals in Diary order.
  final List<UserMeal> meals;

  /// Every meal of [meals] is present, an empty one with an empty list. An entry of a meal the list does
  /// not have is listed under the first meal.
  final Map<Meal, List<DiaryEntry>> entriesByMeal;
  final DayTotals totals;
}

/// Follows the entries of a day and sums them against the goals (FR-003).
class WatchDay {
  const WatchDay(this._repository);

  final EntryRepository _repository;

  Stream<DiaryDay> call(
    LocalDate date,
    DailyGoals goals,
    List<UserMeal> meals,
  ) {
    return _repository.watchDay(date).map((entries) {
      final byMeal = {for (final m in meals) m.meal: <DiaryEntry>[]};
      for (final entry in entries) {
        byMeal[resolveMeal(entry.meal, meals)]?.add(entry);
      }
      return DiaryDay(
        date: date,
        goals: goals,
        meals: meals,
        entriesByMeal: byMeal,
        totals: DayTotals.of(entries, meals, goals.kcal),
      );
    });
  }
}
