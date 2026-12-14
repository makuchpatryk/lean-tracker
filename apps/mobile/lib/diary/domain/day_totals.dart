import 'diary_entry.dart';
import 'meal.dart';
import 'meal_list.dart';
import 'nutrition.dart';

/// What a day adds up to against the kcal goal (FR-003).
final class DayTotals {
  const DayTotals({
    required this.perMeal,
    required this.total,
    required this.remainingKcal,
  });

  /// Sums [entries] per meal of [meals]. Every meal of the list is present, an empty one with zeros; an
  /// entry of a meal the list does not have counts for the first meal (see [resolveMeal]). Sums use the
  /// unrounded values; `remainingKcal` is the goal minus the total and is negative over the goal.
  factory DayTotals.of(
    List<DiaryEntry> entries,
    List<UserMeal> meals,
    int goalKcal,
  ) {
    final perMeal = {for (final m in meals) m.meal: Nutrition.zero};
    for (final entry in entries) {
      final meal = resolveMeal(entry.meal, meals);
      perMeal[meal] = (perMeal[meal] ?? Nutrition.zero) + entry.nutrition;
    }
    final total = perMeal.values.fold(Nutrition.zero, (sum, n) => sum + n);
    return DayTotals(
      perMeal: perMeal,
      total: total,
      remainingKcal: goalKcal - total.kcal,
    );
  }

  final Map<Meal, Nutrition> perMeal;
  final Nutrition total;
  final double remainingKcal;
}
