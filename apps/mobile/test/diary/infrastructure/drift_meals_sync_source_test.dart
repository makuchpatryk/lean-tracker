import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/infrastructure/drift_meal_repository.dart';
import 'package:lean_tracker/diary/infrastructure/drift_meals_sync_source.dart';

Map<String, Object?> remoteMeal({
  String id = 'c1',
  Object? name = 'Brunch',
  Object? position = 5,
  String updatedAt = '2026-12-14T10:00:00.000Z',
  String? deletedAt,
}) => {
  'id': id,
  'name': name,
  'position': position,
  'updated_at': updatedAt,
  'deleted_at': deletedAt,
};

void main() {
  late AppDatabase db;
  late DriftMealsSyncSource source;
  late DriftMealRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    source = DriftMealsSyncSource(db, 'user-a');
    repository = DriftMealRepository(db, 'user-a');
  });
  tearDown(() => db.close());

  test('the collection is meals', () {
    expect(source.collection, 'meals');
  });

  test('a changed meal is pending and goes out as SyncMeal JSON', () async {
    final now = DateTime.utc(2026, 12, 14, 10);
    await repository.save([
      const UserMeal(meal: Meal('c1'), position: 5, name: 'Brunch'),
    ], now);

    final pending = await source.pending(10);

    expect(pending.single.key, 'c1');
    expect(pending.single.updatedAt, now);
    expect(pending.single.json['name'], 'Brunch');
    expect(pending.single.json['position'], 5);
    expect(await source.pendingKeys(), {'c1'});
  });

  test('the seeded defaults are not pending', () async {
    await repository.meals();

    expect(await source.pending(10), isEmpty);
  });

  test('markSynced clears pending only while the time is the same', () async {
    final first = DateTime.utc(2026, 12, 14, 10);
    await repository.save([
      const UserMeal(meal: Meal('c1'), position: 5, name: 'A'),
    ], first);
    await repository.save([
      const UserMeal(meal: Meal('c1'), position: 5, name: 'B'),
    ], first.add(const Duration(minutes: 1)));

    await source.markSynced('c1', first);
    expect(await source.pendingKeys(), {'c1'});

    await source.markSynced('c1', first.add(const Duration(minutes: 1)));
    expect(await source.pendingKeys(), isEmpty);
  });

  group('applyRemote', () {
    test('stores a valid meal as not pending', () async {
      await source.applyRemote(remoteMeal());

      final meals = await repository.meals();
      expect(meals.last.meal, const Meal('c1'));
      expect(meals.last.name, 'Brunch');
      expect(await source.pendingKeys(), isEmpty);
    });

    test('replaces a default with the server version', () async {
      await repository.meals();

      await source.applyRemote(
        remoteMeal(id: 'lunch', name: 'Work lunch', position: 2),
      );

      final lunch = (await repository.meals()).firstWhere(
        (m) => m.meal == Meal.lunch,
      );
      expect(lunch.name, 'Work lunch');
    });

    test('a tombstone removes the meal from the list', () async {
      await repository.meals();

      await source.applyRemote(
        remoteMeal(
          id: 'snack',
          name: null,
          position: 3,
          deletedAt: '2026-12-14T10:00:00.000Z',
        ),
      );

      expect(
        (await repository.meals()).map((m) => m.meal),
        isNot(contains(Meal.snack)),
      );
    });

    final invalid = <String, Map<String, Object?>>{
      'empty id': remoteMeal(id: ''),
      'id over 64 characters': remoteMeal(id: 'm' * 65),
      'blank name': remoteMeal(name: '   '),
      'name over 40 characters': remoteMeal(name: 'a' * 41),
      'negative position': remoteMeal(position: -1),
      'position over 999': remoteMeal(position: 1000),
      'position that is not a number': remoteMeal(position: 'first'),
      'no updated_at': {'id': 'c1', 'position': 1},
    };
    for (final MapEntry(:key, :value) in invalid.entries) {
      test('ignores a meal with $key', () async {
        await source.applyRemote(value);

        final rows = await db.customSelect('SELECT id FROM meals').get();
        expect(rows, isEmpty);
        expect(source.keyOf(value), isNull);
      });
    }
  });

  test('keyOf is the id of a valid meal', () {
    expect(source.keyOf(remoteMeal(id: 'k1')), 'k1');
  });

  test('discard and clear touch only this user', () async {
    final other = DriftMealsSyncSource(db, 'user-b');
    await other.applyRemote(remoteMeal(id: 'c1'));
    await source.applyRemote(remoteMeal(id: 'c1'));

    await source.discard('c1');
    expect(
      await db.customSelect("SELECT user_id FROM meals").get(),
      hasLength(1),
    );

    await source.applyRemote(remoteMeal(id: 'c2'));
    await source.clear();
    final left = await db.customSelect('SELECT user_id FROM meals').get();
    expect(left.map((r) => r.data['user_id']), ['user-b']);
  });
}
