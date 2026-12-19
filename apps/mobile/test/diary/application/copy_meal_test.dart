import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/diary/application/copy_meal.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/domain/units.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import '../../support/diary_samples.dart';
import '../../support/fakes.dart';

void main() {
  late FakeEntryRepository repository;
  late FakeClock clock;
  late FakeMealRepository meals;
  late CopyMeal copyMeal;
  const target = LocalDate(2026, 11, 26);

  setUp(() async {
    repository = FakeEntryRepository();
    clock = FakeClock(DateTime.utc(2026, 11, 26, 7));
    meals = FakeMealRepository();
    copyMeal = CopyMeal(repository, meals, clock, FakeUuid());
    await repository.save(entryOf(id: 'a', quantity: 100));
    await repository.save(
      entryOf(
        id: 'b',
        snapshot: servingProduct,
        quantity: 2,
        unit: EntryUnit.serving,
      ),
    );
    await repository.save(entryOf(id: 'c', meal: Meal.dinner));
  });

  Future<CopyMealResult> copy({
    LocalDate? toDate,
    Meal toMeal = Meal.lunch,
    Meal fromMeal = Meal.breakfast,
  }) => copyMeal(
    fromDate: day,
    fromMeal: fromMeal,
    toDate: toDate ?? target,
    toMeal: toMeal,
  );

  test(
    'copies every live entry of the meal and keeps the sources (FR-010)',
    () async {
      final result = await copy();

      expect(result, isA<CopyDone>());
      expect((result as CopyDone).count, 2);
      final copies = await repository.watchDay(target).first;
      expect(copies, hasLength(2));
      expect(copies.every((e) => e.meal == Meal.lunch), isTrue);
      expect((await repository.watchDay(day).first).map((e) => e.id), [
        'a',
        'b',
        'c',
      ]);
    },
  );

  test(
    'the copies have new ids, updatedAt now, and the source values (BR-007)',
    () async {
      await copy();

      final copies = await repository.watchDay(target).first;
      expect(copies.map((e) => e.id), ['id-1', 'id-2']);
      expect(copies.last.updatedAt, clock.current);
      expect(copies.first.snapshot, plainProduct);
      expect(copies.first.quantity, 100);
      expect(copies.last.snapshot, servingProduct);
      expect(copies.last.unit, EntryUnit.serving);
      expect(copies.last.quantity, 2);
    },
  );

  test('the copies keep the order of the source', () async {
    await copy();

    final copies = await repository.watchDay(target).first;

    expect(copies.map((e) => e.snapshot.name), ['Plain', 'Served']);
  });

  test('the copies are a second apart, none later than now (R6)', () async {
    await copy();

    final copies = await repository.watchDay(target).first;

    expect(copies.map((e) => e.updatedAt), [
      clock.current.subtract(const Duration(seconds: 1)),
      clock.current,
    ]);
  });

  test(
    'an entry of a meal the list lacks is copied with the first meal (R11)',
    () async {
      await repository.save(entryOf(id: 'orphan', meal: const Meal('gone')));

      final result = await copy() as CopyDone;

      expect(result.count, 3);
      expect(
        (await repository.watchDay(target).first).map((e) => e.snapshot.name),
        hasLength(3),
      );
    },
  );

  test('an entry of another known meal is not copied with this one', () async {
    final result = await copy(fromMeal: Meal.dinner) as CopyDone;

    expect(result.count, 1);
  });

  test('reports the count and the total kcal', () async {
    final result = await copy() as CopyDone;

    // 100 g of 200 kcal/100 g, plus 2 servings of 30 g at 100 kcal/100 g.
    expect(result.kcal, closeTo(260, 0.001));
  });

  test('copies into the same meal and day, adding duplicates (Q7)', () async {
    await copy(toDate: day, toMeal: Meal.breakfast);

    expect(await repository.watchDay(day).first, hasLength(5));
  });

  test('copies into a meal that already has entries and keeps them', () async {
    await copy(toDate: day, toMeal: Meal.dinner);

    final dinner = (await repository.watchDay(day).first)
        .where((e) => e.meal == Meal.dinner)
        .toList();
    expect(dinner, hasLength(3));
    expect(dinner.map((e) => e.id), contains('c'));
  });

  test('does not copy soft-deleted entries', () async {
    await repository.save(
      entryOf(id: 'a').delete(DateTime.utc(2026, 11, 25, 12)),
    );

    final result = await copy() as CopyDone;

    expect(result.count, 1);
  });

  test('an empty meal is CopyEmpty and writes nothing', () async {
    final result = await copy(fromMeal: Meal.snack);

    expect(result, isA<CopyEmpty>());
    expect(repository.stored, hasLength(3));
  });

  test('a failed save is CopyNotSaved and the source is unchanged', () async {
    repository.failSaves = true;

    final result = await copy();

    expect(result, isA<CopyNotSaved>());
    expect(repository.stored, hasLength(3));
  });
}
