import '../../kernel/clock.dart';
import '../../kernel/limits/limits.dart';
import '../../kernel/uuid.dart';
import '../domain/meal.dart';
import '../domain/meal_list.dart';
import 'entry_repository.dart';
import 'meal_history.dart';
import 'meal_repository.dart';

/// Result of [AddMeal], [RenameMeal], [ReorderMeals] and [DeleteMeal]. Failures are values (AD5).
sealed class MealResult {
  const MealResult();
}

final class MealDone extends MealResult {
  const MealDone();
}

/// The name is not 1 to 40 characters (BR-005).
final class MealNameRejected extends MealResult {
  const MealNameRejected();
}

/// The list already has the most meals it may have.
final class MealLimitReached extends MealResult {
  const MealLimitReached();
}

/// The change breaks a rule of the list: an unknown meal, the last meal, or a target that is the meal
/// itself or not in the list.
final class MealRefused extends MealResult {
  const MealRefused();
}

/// The whole history could not be brought to the device, so the entries of the meal could not all be moved;
/// nothing changed (R10). Only deleting a meal needs it.
final class MealHistoryUnavailable extends MealResult {
  const MealHistoryUnavailable();
}

/// The change could not be written; nothing changed.
final class MealNotSaved extends MealResult {
  const MealNotSaved();
}

MealResult _written(SaveResult result) => switch (result) {
  Saved() => const MealDone(),
  SaveFailed() => const MealNotSaved(),
};

/// Adds a custom meal at the end of the list: 1 to 10 meals, a name of 1 to 40 characters (BR-005). The
/// meal gets a uuid as its id.
class AddMeal {
  const AddMeal(this._repository, this._clock, this._uuid);

  final MealRepository _repository;
  final Clock _clock;
  final Uuid _uuid;

  Future<MealResult> call(String rawName) async {
    final name = cleanMealName(rawName);
    if (name == null) return const MealNameRejected();
    final meals = await _repository.meals();
    if (meals.length >= Limits.mealsMax) return const MealLimitReached();
    final position = meals.isEmpty ? 0 : meals.last.position + 1;
    if (position > Limits.mealPositionMax) return const MealLimitReached();
    return _written(
      await _repository.save([
        UserMeal(meal: Meal(_uuid.v4()), position: position, name: name),
      ], _clock.now().toUtc()),
    );
  }
}

/// Gives a meal a name of its own, a default meal as well (BR-005).
class RenameMeal {
  const RenameMeal(this._repository, this._clock);

  final MealRepository _repository;
  final Clock _clock;

  Future<MealResult> call(Meal meal, String rawName) async {
    final name = cleanMealName(rawName);
    if (name == null) return const MealNameRejected();
    final current = (await _repository.meals())
        .where((m) => m.meal == meal)
        .firstOrNull;
    if (current == null) return const MealRefused();
    if (current.name == name) return const MealDone();
    return _written(
      await _repository.save([
        current.copyWith(name: name),
      ], _clock.now().toUtc()),
    );
  }
}

/// Puts the meals in the order of [order], which must name every meal of the list once. Only the meals
/// that change place are written, so only they are sent to the server (FR-013).
class ReorderMeals {
  const ReorderMeals(this._repository, this._clock);

  final MealRepository _repository;
  final Clock _clock;

  Future<MealResult> call(List<Meal> order) async {
    final meals = await _repository.meals();
    final byId = {for (final m in meals) m.meal: m};
    if (order.length != meals.length ||
        order.toSet().length != order.length ||
        order.any((m) => !byId.containsKey(m))) {
      return const MealRefused();
    }
    final changed = [
      for (final (index, meal) in order.indexed)
        if (byId[meal]!.position != index)
          byId[meal]!.copyWith(position: index),
    ];
    if (changed.isEmpty) return const MealDone();
    return _written(await _repository.save(changed, _clock.now().toUtc()));
  }
}

/// Deletes a meal and moves its entries to [moveTo], so nothing is lost (BR-005). The last meal cannot be
/// deleted. Every entry of the meal moves, also those of days the phone has not fetched yet: the history
/// is completed first, and a phone that cannot complete it deletes nothing (R10).
class DeleteMeal {
  const DeleteMeal(this._repository, this._clock, this._history);

  final MealRepository _repository;
  final Clock _clock;
  final MealHistory _history;

  Future<MealResult> call(Meal meal, {required Meal moveTo}) async {
    final meals = await _repository.meals();
    final known = {for (final m in meals) m.meal};
    if (meals.length <= Limits.mealsMin ||
        meal == moveTo ||
        !known.contains(meal) ||
        !known.contains(moveTo)) {
      return const MealRefused();
    }
    if (!await _history.ensureComplete()) return const MealHistoryUnavailable();
    return _written(
      await _repository.delete(
        meal: meal,
        moveTo: moveTo,
        now: _clock.now().toUtc(),
      ),
    );
  }
}
