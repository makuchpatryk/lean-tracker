import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/diary/application/entry_repository.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entry_repository.dart';
import 'package:lean_tracker/diary/infrastructure/drift_meal_repository.dart';

import '../../support/diary_samples.dart';

void main() {
  late AppDatabase db;
  late DriftMealRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftMealRepository(db, 'user-a');
  });
  tearDown(() => db.close());

  Future<List<Map<String, Object?>>> rows(String sql) async => [
    for (final r in await db.customSelect(sql).get()) r.data,
  ];

  test('a new user gets the five defaults, not pending (BR-005)', () async {
    final meals = await repository.meals();

    expect(meals.map((m) => m.meal), Meal.defaults);
    expect(meals.every((m) => m.name == null), isTrue);
    final pending = await rows('SELECT COUNT(*) AS n FROM meals WHERE pending');
    expect(pending.single['n'], 0);
  });

  test('the defaults are written once', () async {
    await repository.meals();
    await repository.meals();

    final count = await rows('SELECT COUNT(*) AS n FROM meals');
    expect(count.single['n'], 5);
  });

  test('a user who deleted every default does not get them back', () async {
    await repository.meals();
    await db.customStatement(
      "UPDATE meals SET deleted_at = 1796000000 WHERE user_id = 'user-a'",
    );

    expect(await repository.meals(), isEmpty);
  });

  test('save stamps the meals and marks them pending', () async {
    final now = DateTime.utc(2026, 12, 14, 10);
    // The defaults first: every use case reads the list before a change.
    await repository.meals();
    await repository.save([
      const UserMeal(meal: Meal.lunch, position: 2, name: 'Work lunch'),
      const UserMeal(meal: Meal('c1'), position: 5, name: 'Brunch'),
    ], now);

    final meals = await repository.meals();
    expect(meals.map((m) => m.name), [
      null,
      null,
      'Work lunch',
      null,
      null,
      'Brunch',
    ]);
    final pending = await rows(
      "SELECT id FROM meals WHERE pending ORDER BY id",
    );
    expect(pending.map((r) => r['id']), ['c1', 'lunch']);
  });

  test('the list is ordered by position', () async {
    await repository.save([
      const UserMeal(meal: Meal.dinner, position: 0),
    ], DateTime.utc(2026, 12, 14));

    final meals = await repository.meals();
    expect(meals.first.meal, Meal.dinner);
  });

  test(
    'delete moves the entries of every day and marks both pending',
    () async {
      final entries = DriftEntryRepository(db, 'user-a');
      await entries.save(entryOf(id: 'a', meal: Meal.snack));
      await entries.save(
        entryOf(id: 'b', date: day.addDays(1), meal: Meal.snack),
      );
      await entries.save(entryOf(id: 'c', meal: Meal.lunch));
      await repository.meals();
      await db.customStatement('UPDATE diary_entries SET pending = 0');
      final now = DateTime.utc(2026, 12, 14, 10);

      final result = await repository.delete(
        meal: Meal.snack,
        moveTo: Meal.dinner,
        now: now,
      );

      expect(result, isA<Saved>());
      expect((await repository.meals()).map((m) => m.meal), [
        Meal.breakfast,
        Meal.secondBreakfast,
        Meal.lunch,
        Meal.dinner,
      ]);
      final moved = await rows(
        "SELECT id, meal, pending FROM diary_entries ORDER BY id",
      );
      expect(moved, [
        {'id': 'a', 'meal': 'dinner', 'pending': 1},
        {'id': 'b', 'meal': 'dinner', 'pending': 1},
        {'id': 'c', 'meal': 'lunch', 'pending': 0},
      ]);
      final gone = await rows(
        "SELECT pending, deleted_at FROM meals WHERE id = 'snack'",
      );
      expect(gone.single['pending'], 1);
      expect(gone.single['deleted_at'], isNotNull);
    },
  );

  test('another user has their own list and their own entries', () async {
    final other = DriftMealRepository(db, 'user-b');
    await repository.meals();
    await other.meals();
    await DriftEntryRepository(
      db,
      'user-b',
    ).save(entryOf(id: 'x', meal: Meal.snack));

    await repository.delete(
      meal: Meal.snack,
      moveTo: Meal.dinner,
      now: DateTime.utc(2026, 12, 14),
    );

    expect((await other.meals()).map((m) => m.meal), Meal.defaults);
    final entry = await rows("SELECT meal FROM diary_entries WHERE id = 'x'");
    expect(entry.single['meal'], 'snack');
  });

  test('a database error becomes SaveFailed', () async {
    await db.customStatement('DROP TABLE meals');

    expect(
      await repository.save([
        const UserMeal(meal: Meal.lunch, position: 2, name: 'X'),
      ], DateTime.utc(2026, 12, 14)),
      isA<SaveFailed>(),
    );
  });
}
