import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kernel/clock.dart';
import '../../kernel/local_date.dart';
import '../../kernel/uuid.dart';
import '../application/add_entry.dart';
import '../application/copy_meal.dart';
import '../application/daily_goals.dart';
import '../application/day_history.dart';
import '../application/delete_entry.dart';
import '../application/detach_product.dart';
import '../application/edit_entry.dart';
import '../application/entry_repository.dart';
import '../application/entry_usage_recorder.dart';
import '../application/manage_meals.dart';
import '../application/meal_history.dart';
import '../application/meal_repository.dart';
import '../application/watch_day.dart';
import '../domain/diary_entry.dart';
import '../domain/meal.dart';

/// Override points (ARCHITECTURE AD9): `app/` plugs in the real adapters, tests plug in fakes. A
/// provider that is not overridden fails loudly instead of running with a hidden default.
final entryRepositoryProvider = Provider<EntryRepository>(
  (ref) => throw UnimplementedError(
    'Override entryRepositoryProvider in the ProviderScope.',
  ),
);

final mealRepositoryProvider = Provider<MealRepository>(
  (ref) => throw UnimplementedError(
    'Override mealRepositoryProvider in the ProviderScope.',
  ),
);

final entryUsageRecorderProvider = Provider<EntryUsageRecorder>(
  (ref) => throw UnimplementedError(
    'Override entryUsageRecorderProvider in the ProviderScope.',
  ),
);

/// Makes sure a day is on the device before the Diary shows it (FR-013).
final dayHistoryProvider = Provider<DayHistory>(
  (ref) => throw UnimplementedError(
    'Override dayHistoryProvider in the ProviderScope.',
  ),
);

/// Brings the whole history to the device before a meal is deleted (R10).
final mealHistoryProvider = Provider<MealHistory>(
  (ref) => throw UnimplementedError(
    'Override mealHistoryProvider in the ProviderScope.',
  ),
);

/// The signed-in user's goals, or null while they are not known.
final dailyGoalsProvider = Provider<DailyGoals?>(
  (ref) => throw UnimplementedError(
    'Override dailyGoalsProvider in the ProviderScope.',
  ),
);

final clockProvider = Provider<Clock>(
  (ref) =>
      throw UnimplementedError('Override clockProvider in the ProviderScope.'),
);

final uuidProvider = Provider<Uuid>(
  (ref) =>
      throw UnimplementedError('Override uuidProvider in the ProviderScope.'),
);

final addEntryProvider = Provider(
  (ref) => AddEntry(
    ref.watch(entryRepositoryProvider),
    ref.watch(clockProvider),
    ref.watch(uuidProvider),
    ref.watch(entryUsageRecorderProvider),
  ),
);

final editEntryProvider = Provider(
  (ref) => EditEntry(
    ref.watch(entryRepositoryProvider),
    ref.watch(clockProvider),
    ref.watch(entryUsageRecorderProvider),
  ),
);

final copyMealProvider = Provider(
  (ref) => CopyMeal(
    ref.watch(entryRepositoryProvider),
    ref.watch(mealRepositoryProvider),
    ref.watch(clockProvider),
    ref.watch(uuidProvider),
  ),
);

final addMealProvider = Provider(
  (ref) => AddMeal(
    ref.watch(mealRepositoryProvider),
    ref.watch(clockProvider),
    ref.watch(uuidProvider),
  ),
);

final renameMealProvider = Provider(
  (ref) =>
      RenameMeal(ref.watch(mealRepositoryProvider), ref.watch(clockProvider)),
);

final reorderMealsProvider = Provider(
  (ref) =>
      ReorderMeals(ref.watch(mealRepositoryProvider), ref.watch(clockProvider)),
);

final deleteMealProvider = Provider(
  (ref) => DeleteMeal(
    ref.watch(mealRepositoryProvider),
    ref.watch(clockProvider),
    ref.watch(mealHistoryProvider),
  ),
);

/// The user's meals in Diary order, live (BR-005).
final mealsProvider = StreamProvider<List<UserMeal>>(
  (ref) => ref.watch(mealRepositoryProvider).watchMeals(),
);

final detachProductProvider = Provider(
  (ref) => DetachProduct(
    ref.watch(entryRepositoryProvider),
    ref.watch(clockProvider),
  ),
);

final deleteEntryProvider = Provider(
  (ref) =>
      DeleteEntry(ref.watch(entryRepositoryProvider), ref.watch(clockProvider)),
);

final watchDayProvider = Provider(
  (ref) => WatchDay(ref.watch(entryRepositoryProvider)),
);

/// The day the Diary shows. Starts at today's local date from the injected clock (BR-004).
final selectedDateProvider = NotifierProvider<SelectedDate, LocalDate>(
  SelectedDate.new,
);

class SelectedDate extends Notifier<LocalDate> {
  /// The date the clock gave last, so a shown "today" can be told from a day the user picked.
  late LocalDate _today;

  @override
  LocalDate build() => _today = _now();

  LocalDate _now() => LocalDate.of(ref.read(clockProvider).now());

  /// Moves a shown "today" on to the current date; any other day stays (BR-004).
  void followToday() {
    final today = _now();
    if (state == _today) state = today;
    _today = today;
  }

  void next() => state = state.addDays(1);

  void previous() => state = state.addDays(-1);

  void set(LocalDate date) => state = date;
}

/// One day of the Diary, live. Without goals there is nothing to show against, so it stays loading;
/// the route guard keeps a user without goals out of the Diary anyway (BP-006). Auto-disposed: the query
/// of a day lives only while a screen watches it, so browsing days does not leave one open query per day
/// behind (R9).
final dayProvider = StreamProvider.autoDispose.family<DiaryDay, LocalDate>((
  ref,
  date,
) {
  final goals = ref.watch(dailyGoalsProvider);
  // The day is built from the entries and the meals: a change of the list rebuilds it.
  final meals = ref.watch(mealsProvider).value;
  if (goals == null || meals == null) return const Stream.empty();
  return ref.watch(watchDayProvider)(date, goals, meals);
});

/// A live entry by id, for the edit form. Auto-disposed, so reopening the form reads the stored entry.
final entryProvider = FutureProvider.autoDispose.family<DiaryEntry?, String>(
  (ref, id) => ref.watch(entryRepositoryProvider).findById(id),
);

/// Whether a day is on the device. A day that is not and cannot be fetched shows a message instead of
/// rows and sums (FR-013). Rebuilt when [dayHistoryProvider] changes, which `app/` ties to finished syncs.
final dayAvailabilityProvider = FutureProvider.autoDispose
    .family<DayHistoryStatus, LocalDate>(
      (ref, date) => ref.watch(dayHistoryProvider).ensureDay(date),
    );
