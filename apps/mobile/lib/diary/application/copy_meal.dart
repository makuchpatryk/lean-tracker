import '../../kernel/clock.dart';
import '../../kernel/local_date.dart';
import '../../kernel/uuid.dart';
import '../domain/meal.dart';
import '../domain/meal_list.dart';
import 'entry_repository.dart';
import 'meal_repository.dart';

/// Result of [CopyMeal].
sealed class CopyMealResult {
  const CopyMealResult();
}

/// [count] copies were stored, adding up to [kcal].
final class CopyDone extends CopyMealResult {
  const CopyDone({required this.count, required this.kcal});

  final int count;
  final double kcal;
}

/// The source meal has no live entries, so there was nothing to copy (BP-004).
final class CopyEmpty extends CopyMealResult {
  const CopyEmpty();
}

/// The copies could not be stored; nothing was written and the source is unchanged.
final class CopyNotSaved extends CopyMealResult {
  const CopyNotSaved();
}

/// Copies every live entry of one meal of a day to another meal and day (FR-010, BP-004). Each copy gets
/// a new id and an `updatedAt` at most a few seconds before now, and keeps the snapshot, quantity and unit (BR-007). The copies are stored
/// together, so a failure never leaves half a meal. Copying does not touch the recents (FR-009): the
/// user did not choose a product.
class CopyMeal {
  const CopyMeal(this._repository, this._meals, this._clock, this._uuid);

  final EntryRepository _repository;
  final MealRepository _meals;
  final Clock _clock;
  final Uuid _uuid;

  Future<CopyMealResult> call({
    required LocalDate fromDate,
    required Meal fromMeal,
    required LocalDate toDate,
    required Meal toMeal,
  }) async {
    final day = await _repository.watchRange(fromDate, fromDate).first;
    // The meal as the Diary shows it: an entry of a meal the list does not have sits under the first meal
    // (AD20), so it is copied with that meal, and the screen counts the same entries (R11).
    final meals = await _meals.meals();
    final sources = [
      for (final entry in day)
        if (resolveMeal(entry.meal, meals) == fromMeal) entry,
    ];
    if (sources.isEmpty) return const CopyEmpty();

    final now = _clock.now().toUtc();
    // One second apart, the last copy at `now`: a day orders by `updatedAt`, Drift stores it with the
    // precision of a second, and the server cuts a time from the future back to its own clock, so the
    // order has to survive both (R6).
    final copies = [
      for (final (index, source) in sources.indexed)
        source.copyTo(
          id: _uuid.v4(),
          date: toDate,
          meal: toMeal,
          now: now.subtract(Duration(seconds: sources.length - 1 - index)),
        ),
    ];
    return switch (await _repository.saveAll(copies)) {
      Saved() => CopyDone(
        count: copies.length,
        kcal: copies.fold(0.0, (sum, entry) => sum + entry.nutrition.kcal),
      ),
      SaveFailed() => const CopyNotSaved(),
    };
  }
}
