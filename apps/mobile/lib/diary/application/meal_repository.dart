import '../domain/meal.dart';
import 'entry_repository.dart';

/// Where the user's list of meals lives (BR-005). Declared here, implemented in `infrastructure`. One
/// instance serves one signed-in user (BR-001).
abstract interface class MealRepository {
  /// The live meals in Diary order, again whenever they change. A user who has no meals yet first gets
  /// the five defaults.
  Stream<List<UserMeal>> watchMeals();

  /// The live meals in Diary order, the five defaults for a new user.
  Future<List<UserMeal>> meals();

  /// Writes [meals] (new, renamed or moved): each is stamped with [now] and waits for sync.
  Future<SaveResult> save(List<UserMeal> meals, DateTime now);

  /// Deletes [meal] and moves all its entries, of every day, to [moveTo], in one step: either both
  /// happen or neither. Moved entries are stamped with [now] so they sync.
  Future<SaveResult> delete({
    required Meal meal,
    required Meal moveTo,
    required DateTime now,
  });
}
