import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/diary/infrastructure/diary_entries_table.drift.dart';
import 'package:lean_tracker/diary/application/entry_repository.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/domain/product_snapshot.dart';
import 'package:lean_tracker/diary/domain/units.dart';
import 'package:lean_tracker/diary/application/copy_meal.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entry_repository.dart';
import 'package:lean_tracker/diary/infrastructure/drift_meal_repository.dart';
import 'package:lean_tracker/kernel/uuid.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import '../../support/diary_samples.dart';
import '../../support/fakes.dart';

/// Ids that sort against the order of creation, so a tie on `updated_at` would reverse the copies.
class _DescendingUuid implements Uuid {
  var _n = 10;

  @override
  String v4() => 'id-${_n--}';
}

void main() {
  late AppDatabase db;
  late DriftEntryRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftEntryRepository(db, 'user-a');
  });

  tearDown(() => db.close());

  test(
    'saves and reads back every field, with a null serving size and source ref',
    () async {
      final entry = entryOf(
        meal: Meal.dinner,
        quantity: 150.5,
        updatedAt: DateTime.utc(2026, 11, 25, 18, 30, 15),
      );

      expect(await repository.save(entry), isA<Saved>());
      final read = await repository.findById('e1');

      expect(read, isNotNull);
      expect(read?.snapshot, plainProduct);
      expect(read?.snapshot.servingSize, isNull);
      expect(read?.snapshot.sourceRef, isNull);
      expect(read?.meal, Meal.dinner);
      expect(read?.entryDate, day);
      expect(read?.quantity, 150.5);
      expect(read?.unit, EntryUnit.g);
      expect(read?.updatedAt, DateTime.utc(2026, 11, 25, 18, 30, 15));
      expect(read?.deletedAt, isNull);
    },
  );

  test('saves and reads back a serving size and a source ref', () async {
    await repository.save(
      entryOf(snapshot: servingProduct, quantity: 2, unit: EntryUnit.serving),
    );

    final read = await repository.findById('e1');

    expect(read?.snapshot, servingProduct);
    expect(read?.unit, EntryUnit.serving);
  });

  test('saving the same id again replaces the row', () async {
    await repository.save(entryOf());
    await repository.save(entryOf(quantity: 250));

    expect((await repository.findById('e1'))?.quantity, 250);
  });

  group('pending (FR-013)', () {
    Future<bool> pendingOf(String id) async => (await (db.select(
      db.diaryEntries,
    )..where((t) => t.id.equals(id))).getSingle()).pending;

    test('a saved entry is pending', () async {
      await repository.save(entryOf());

      expect(await pendingOf('e1'), isTrue);
    });

    test('every entry of saveAll is pending', () async {
      await repository.saveAll([entryOf(id: 'a'), entryOf(id: 'b')]);

      expect(await pendingOf('a'), isTrue);
      expect(await pendingOf('b'), isTrue);
    });

    test('an edit of a synced entry makes it pending again', () async {
      await repository.save(entryOf());
      await (db.update(
        db.diaryEntries,
      )).write(const DiaryEntriesCompanion(pending: Value(false)));

      await repository.save(entryOf(quantity: 250));

      expect(await pendingOf('e1'), isTrue);
    });

    test('a soft delete is pending too', () async {
      final entry = entryOf();
      await repository.save(entry);
      await (db.update(
        db.diaryEntries,
      )).write(const DiaryEntriesCompanion(pending: Value(false)));

      await repository.save(entry.delete(DateTime.utc(2026, 11, 25, 12)));

      expect(await pendingOf('e1'), isTrue);
    });
  });

  group('watchDay', () {
    test('returns only the entries of that date', () async {
      await repository.save(entryOf(id: 'today'));
      await repository.save(entryOf(id: 'tomorrow', date: day.addDays(1)));

      final entries = await repository.watchDay(day).first;

      expect(entries.map((e) => e.id), ['today']);
    });

    test('hides soft-deleted rows (PRD §13)', () async {
      final entry = entryOf();
      await repository.save(entry);
      await repository.save(entry.delete(DateTime.utc(2026, 11, 25, 12)));

      expect(await repository.watchDay(day).first, isEmpty);
      expect(await repository.findById('e1'), isNull);
    });

    test('orders by updatedAt, then id', () async {
      await repository.save(
        entryOf(id: 'b', updatedAt: DateTime.utc(2026, 11, 25, 9)),
      );
      await repository.save(
        entryOf(id: 'c', updatedAt: DateTime.utc(2026, 11, 25, 8)),
      );
      await repository.save(
        entryOf(id: 'a', updatedAt: DateTime.utc(2026, 11, 25, 9)),
      );

      final entries = await repository.watchDay(day).first;

      expect(entries.map((e) => e.id), ['c', 'a', 'b']);
    });

    test('emits again after a save', () async {
      final emissions = expectLater(
        repository.watchDay(day).map((entries) => entries.length),
        emitsInOrder([0, 1]),
      );
      await pumpEventQueue();

      await repository.save(entryOf());

      await emissions;
    });
  });

  group('watchRange', () {
    test('includes both ends and nothing outside them', () async {
      for (var offset = -1; offset <= 3; offset++) {
        await repository.save(
          entryOf(id: 'd$offset', date: day.addDays(offset)),
        );
      }

      final entries = await repository.watchRange(day, day.addDays(2)).first;

      expect(entries.map((e) => e.id), ['d0', 'd1', 'd2']);
    });

    test('orders by date, then updatedAt, then id', () async {
      await repository.save(
        entryOf(id: 'late', date: day.addDays(1), updatedAt: t0),
      );
      await repository.save(entryOf(id: 'b', updatedAt: t0));
      await repository.save(entryOf(id: 'a', updatedAt: t0));

      final entries = await repository.watchRange(day, day.addDays(1)).first;

      expect(entries.map((e) => e.id), ['a', 'b', 'late']);
    });

    test('works across a month end', () async {
      const end = LocalDate(2026, 11, 30);
      await repository.save(entryOf(id: 'nov', date: end));
      await repository.save(entryOf(id: 'dec', date: end.addDays(1)));

      final entries = await repository.watchRange(end, end.addDays(1)).first;

      expect(entries.map((e) => e.id), ['nov', 'dec']);
    });

    test('hides soft-deleted rows', () async {
      final entry = entryOf();
      await repository.save(entry);
      await repository.save(entry.delete(DateTime.utc(2026, 11, 25, 12)));

      expect(await repository.watchRange(day, day).first, isEmpty);
    });

    test('hides another user\'s rows (BR-001)', () async {
      await DriftEntryRepository(db, 'user-b').save(entryOf());

      expect(await repository.watchRange(day, day).first, isEmpty);
    });

    test('emits again after a save', () async {
      final emissions = expectLater(
        repository.watchRange(day, day).map((entries) => entries.length),
        emitsInOrder([0, 1]),
      );
      await pumpEventQueue();

      await repository.save(entryOf());

      await emissions;
    });
  });

  group('saveAll', () {
    test('stores every entry', () async {
      final result = await repository.saveAll([
        entryOf(id: 'a'),
        entryOf(id: 'b'),
      ]);

      expect(result, isA<Saved>());
      expect((await repository.watchDay(day).first).map((e) => e.id), [
        'a',
        'b',
      ]);
    });

    test('stores nothing when one entry fails', () async {
      // A trigger makes the second insert fail, as a full disk or a locked file would.
      await db.customStatement('''
        CREATE TRIGGER fail_second BEFORE INSERT ON diary_entries
        WHEN NEW.id = 'bad' BEGIN SELECT RAISE(ABORT, 'boom'); END
      ''');

      final result = await repository.saveAll([
        entryOf(id: 'good'),
        entryOf(id: 'bad'),
      ]);

      expect(result, isA<SaveFailed>());
      expect(await repository.watchDay(day).first, isEmpty);
    });

    test("does not overwrite another user's row (BR-001)", () async {
      await DriftEntryRepository(db, 'user-b').save(entryOf(quantity: 100));

      await repository.saveAll([entryOf(quantity: 999)]);

      expect(
        await DriftEntryRepository(db, 'user-b').findById('e1'),
        isNotNull,
      );
      expect(
        (await DriftEntryRepository(db, 'user-b').findById('e1'))?.quantity,
        100,
      );
    });
  });

  test('copied entries read back in the order of the source (R6)', () async {
    await repository.save(entryOf(id: 'a', quantity: 1));
    await repository.save(entryOf(id: 'b', quantity: 2));
    await repository.save(entryOf(id: 'c', quantity: 3));
    const target = LocalDate(2026, 11, 26);

    await CopyMeal(
      repository,
      DriftMealRepository(db, 'user-a'),
      FakeClock(DateTime.utc(2026, 11, 26, 7)),
      _DescendingUuid(),
    )(
      fromDate: day,
      fromMeal: Meal.breakfast,
      toDate: target,
      toMeal: Meal.lunch,
    );

    final copies = await repository.watchDay(target).first;
    expect(copies.map((e) => e.quantity), [1, 2, 3]);
  });

  group('user isolation (BR-001)', () {
    late DriftEntryRepository other;

    setUp(() => other = DriftEntryRepository(db, 'user-b'));

    test("user B's repository sees none of user A's rows", () async {
      await repository.save(entryOf());

      expect(await other.watchDay(day).first, isEmpty);
      expect(await other.findById('e1'), isNull);
    });

    test(
      "saving an id owned by user A from user B leaves A's row unchanged",
      () async {
        await repository.save(entryOf(quantity: 100));

        await other.save(entryOf(quantity: 999, meal: Meal.snack));

        final mine = await repository.findById('e1');
        expect(mine?.quantity, 100);
        expect(mine?.meal, Meal.breakfast);
        expect(await other.findById('e1'), isNull);
      },
    );
  });

  test('a row with an unknown stored value is skipped, not a crash', () async {
    await repository.save(entryOf(id: 'good'));
    await db.customStatement(
      "UPDATE diary_entries SET meal = '' WHERE id = 'good'",
    );
    await repository.save(entryOf(id: 'fine'));

    final entries = await repository.watchDay(day).first;

    expect(entries.map((e) => e.id), ['fine']);
  });

  test('a database error becomes SaveFailed', () async {
    await db.customStatement('DROP TABLE diary_entries');

    expect(await repository.save(entryOf()), isA<SaveFailed>());
  });

  test(
    'detachProduct turns the entries of an own product into entries typed in by hand',
    () async {
      const own = ProductSnapshot(
        name: 'Skyr',
        baseUnit: BaseUnit.g,
        kcalPer100: 63,
        proteinPer100: 11,
        fatPer100: 0.2,
        carbsPer100: 4,
        source: EntrySource.own,
        sourceRef: 'p1',
      );
      const otherOwn = ProductSnapshot(
        name: 'Other',
        baseUnit: BaseUnit.g,
        kcalPer100: 1,
        proteinPer100: 1,
        fatPer100: 1,
        carbsPer100: 1,
        source: EntrySource.own,
        sourceRef: 'p2',
      );
      await repository.save(entryOf(id: 'a', snapshot: own));
      await repository.save(
        entryOf(id: 'b', snapshot: own, date: day.addDays(1)),
      );
      await repository.save(entryOf(id: 'c', snapshot: otherOwn));
      await db.customStatement('UPDATE diary_entries SET pending = 0');
      final now = DateTime.utc(2026, 12, 14, 10);

      final result = await repository.detachProduct('p1', now);

      expect(result, isA<Saved>());
      final a = await repository.findById('a');
      expect(a?.snapshot.source, EntrySource.manual);
      expect(a?.snapshot.sourceRef, isNull);
      expect(a?.snapshot.name, 'Skyr');
      expect(a?.snapshot.kcalPer100, 63);
      expect(a?.updatedAt, now);
      expect(
        (await repository.findById('b'))?.snapshot.source,
        EntrySource.manual,
      );
      final untouched = await repository.findById('c');
      expect(untouched?.snapshot.sourceRef, 'p2');
      final pending = await db
          .customSelect(
            'SELECT id FROM diary_entries WHERE pending ORDER BY id',
          )
          .get();
      expect(pending.map((r) => r.data['id']), ['a', 'b']);
    },
  );

  test('detachProduct leaves another user\'s entries alone', () async {
    const own = ProductSnapshot(
      name: 'Skyr',
      baseUnit: BaseUnit.g,
      kcalPer100: 63,
      proteinPer100: 11,
      fatPer100: 0.2,
      carbsPer100: 4,
      source: EntrySource.own,
      sourceRef: 'p1',
    );
    final other = DriftEntryRepository(db, 'user-b');
    await other.save(entryOf(id: 'x', snapshot: own));

    await repository.detachProduct('p1', DateTime.utc(2026, 12, 14));

    expect((await other.findById('x'))?.snapshot.source, EntrySource.own);
  });
}
