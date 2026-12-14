import '../../kernel/limits/limits.dart';
import 'meal.dart';

/// The meal an entry belongs to in [meals]: its own, or, when the list does not have it any more (an
/// entry from another phone that has not seen a deletion yet), the first meal of the list. The entry
/// itself is not changed. With no list the entry's own meal stays.
Meal resolveMeal(Meal entryMeal, List<UserMeal> meals) {
  if (meals.isEmpty || meals.any((m) => m.meal == entryMeal)) return entryMeal;
  return meals.first.meal;
}

/// A name for the list of meals, trimmed, or null when it is not 1 to 40 characters (BR-005).
String? cleanMealName(String raw) {
  final name = raw.trim();
  final length = name.runes.length;
  if (length < Limits.mealNameMin || length > Limits.mealNameMax) return null;
  return name;
}
