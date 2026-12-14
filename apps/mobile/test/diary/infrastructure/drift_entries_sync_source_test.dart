import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entries_sync_source.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entry_repository.dart';
import 'package:lean_tracker/diary/domain/units.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import '../../support/diary_samples.dart';

Map<String, Object?> remoteEntry({
  String id = 'r1',
  String date = '2026-11-25',
  String meal = 'lunch',
  String source = 'off',
  String baseUnit = 'g',
  String unit = 'g',
  Object? quantity = 80.0,
  Object? servingSize,
  String updatedAt = '2026-11-25T12:00:00.000Z',
  String? deletedAt,
}) => {
  'id': id,
  'entry_date': date,
  'meal': meal,
  'product_name': 'Oats',
  'source': source,
  'source_ref': '5900000000000',
  'base_unit': baseUnit,
  'kcal_per_100': 370.0,
  'protein_per_100': 13.0,
  'fat_per_100': 7.0,
  'carbs_per_100': 60.0,
  'quantity': quantity,
  'unit': unit,
  'serving_size': servingSize,
  'updated_at': updatedAt,
  'deleted_at': deletedAt,
};

void main() {
  late AppDatabase db;
  late DriftEntryRepository repository;
  late DriftEntriesSyncSource source;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftEntryRepository(db, 'user-a');
    source = DriftEntriesSyncSource(db, 'user-a');
  });

  tearDown(() => db.close());

  test('is the entries collection', () {
    expect(source.collection, 'entries');
  });

  group('pending', () {
    test('lists saved entries as contract JSON, oldest change first', () async {
      await repository.save(
        entryOf(id: 'b', updatedAt: DateTime.utc(2026, 11, 25, 9)),
      );
      await repository.save(
        entryOf(id: 'a', updatedAt: DateTime.utc(2026, 11, 25, 8)),
      );

      final records = await source.pending(10);

      expect(records.map((r) => r.key), ['a', 'b']);
      final json = records.first.json;
      expect(json['id'], 'a');
      expect(json['entry_date'], '2026-11-25');
      expect(json['meal'], 'breakfast');
      expect(json['product_name'], 'Plain');
      expect(json['source'], 'manual');
      expect(json['base_unit'], 'g');
      expect(json['kcal_per_100'], 200);
      expect(json['quantity'], 100);
      expect(json['unit'], 'g');
      expect(json['updated_at'], '2026-11-25T08:00:00.000Z');
      expect(json['deleted_at'], isNull);
    });

    test('carries the tombstone of a deleted entry', () async {
      final entry = entryOf();
      await repository.save(entry.delete(DateTime.utc(2026, 11, 25, 12)));

      final json = (await source.pending(10)).single.json;

      expect(json['deleted_at'], '2026-11-25T12:00:00.000Z');
      expect(json['updated_at'], '2026-11-25T12:00:00.000Z');
    });

    test('respects the limit and sends the UTC instant', () async {
      for (var i = 0; i < 5; i++) {
        await repository.save(
          entryOf(
            id: 'e$i',
            updatedAt: t0.add(Duration(minutes: i)),
          ),
        );
      }

      final records = await source.pending(3);

      expect(records, hasLength(3));
      expect(records.first.updatedAt.isUtc, isTrue);
    });

    test('keys and count follow what is pending', () async {
      await repository.saveAll([entryOf(id: 'a'), entryOf(id: 'b')]);

      expect(await source.pendingKeys(), {'a', 'b'});
      expect(await source.watchPendingCount().first, 2);
    });

    test('only the entries of this user', () async {
      await DriftEntryRepository(db, 'user-b').save(entryOf(id: 'theirs'));
      await repository.save(entryOf(id: 'mine'));

      expect(await source.pendingKeys(), {'mine'});
      expect((await source.pending(10)).map((r) => r.key), ['mine']);
    });

    test('the count emits again when it changes', () async {
      final counts = expectLater(
        source.watchPendingCount(),
        emitsInOrder([0, 1, 0]),
      );
      await pumpEventQueue();

      await repository.save(entryOf());
      await pumpEventQueue();
      await source.markSynced('e1', (await source.pending(1)).single.updatedAt);

      await counts;
    });
  });

  group('markSynced', () {
    test('clears pending when the stamp is unchanged', () async {
      await repository.save(entryOf());
      final record = (await source.pending(10)).single;

      await source.markSynced(record.key, record.updatedAt);

      expect(await source.pendingKeys(), isEmpty);
    });

    test(
      'keeps pending when the entry was edited meanwhile (FR-013)',
      () async {
        await repository.save(entryOf());
        final sent = (await source.pending(10)).single;
        await repository.save(
          entryOf(
            quantity: 250,
            updatedAt: DateTime.utc(2026, 11, 25, 8, 0, 30),
          ),
        );

        await source.markSynced(sent.key, sent.updatedAt);

        expect(await source.pendingKeys(), {'e1'});
      },
    );

    test("does not touch another user's entry", () async {
      await DriftEntryRepository(db, 'user-b').save(entryOf(id: 'theirs'));
      final theirs = await (db.select(
        db.diaryEntries,
      )..where((t) => t.id.equals('theirs'))).getSingle();

      await source.markSynced('theirs', theirs.updatedAt);

      expect(theirs.pending, isTrue);
      expect(
        (await (db.select(
          db.diaryEntries,
        )..where((t) => t.id.equals('theirs'))).getSingle()).pending,
        isTrue,
      );
    });
  });

  group('applyRemote', () {
    test(
      'writes a valid entry as not pending and shows it in the Diary',
      () async {
        await source.applyRemote(remoteEntry());

        expect(await source.pendingKeys(), isEmpty);
        final entry = await repository.findById('r1');
        expect(entry?.snapshot.name, 'Oats');
        expect(entry?.meal, Meal.lunch);
        expect(entry?.quantity, 80);
        expect(entry?.entryDate, const LocalDate(2026, 11, 25));
        expect(entry?.updatedAt, DateTime.utc(2026, 11, 25, 12));
      },
    );

    test('replaces an older version of the same entry', () async {
      await source.applyRemote(remoteEntry(quantity: 80.0));
      await source.applyRemote(
        remoteEntry(quantity: 90.5, updatedAt: '2026-11-25T13:00:00.000Z'),
      );

      expect((await repository.findById('r1'))?.quantity, 90.5);
    });

    test('a tombstone hides the entry', () async {
      await source.applyRemote(remoteEntry());
      await source.applyRemote(
        remoteEntry(
          updatedAt: '2026-11-25T14:00:00.000Z',
          deletedAt: '2026-11-25T14:00:00.000Z',
        ),
      );

      expect(await repository.findById('r1'), isNull);
      final row = await (db.select(
        db.diaryEntries,
      )..where((t) => t.id.equals('r1'))).getSingle();
      expect(row.deletedAt, isNotNull);
    });

    test('accepts the serving unit with a serving size', () async {
      await source.applyRemote(
        remoteEntry(unit: 'serving', servingSize: 30.0, quantity: 2.0),
      );

      expect((await repository.findById('r1'))?.unit, EntryUnit.serving);
    });

    test(
      'accepts a meal id the list of meals does not have (BR-005)',
      () async {
        await source.applyRemote(remoteEntry(meal: '7f0c2b5e-custom'));

        expect(
          (await repository.findById('r1'))?.meal,
          const Meal('7f0c2b5e-custom'),
        );
      },
    );

    final invalid = <String, Map<String, Object?>>{
      'empty meal id': remoteEntry(meal: ''),
      'meal id over 64 characters': remoteEntry(meal: 'm' * 65),
      'unknown source': remoteEntry(source: 'web'),
      'unknown base unit': remoteEntry(baseUnit: 'oz'),
      'unit not allowed for the snapshot': remoteEntry(unit: 'ml'),
      'serving without a serving size': remoteEntry(unit: 'serving'),
      'not a real day': remoteEntry(date: '2026-02-30'),
      'a timestamp instead of a day': remoteEntry(
        date: '2026-11-25T00:00:00.000',
      ),
      'quantity zero': remoteEntry(quantity: 0.0),
      'quantity with two decimals': remoteEntry(quantity: 1.25),
      'quantity above the limit': remoteEntry(quantity: 10000.1),
      'no id': remoteEntry(id: ''),
      'missing fields': {'id': 'x'},
      'wrong types': {...remoteEntry(), 'quantity': 'many'},
    };
    invalid.forEach((name, json) {
      test('ignores an entry with $name', () async {
        await source.applyRemote(json);

        expect(await db.select(db.diaryEntries).get(), isEmpty);
      });
    });

    test("does not overwrite another user's row with the same id", () async {
      await DriftEntryRepository(db, 'user-b').save(entryOf(id: 'shared-id'));

      await source.applyRemote(remoteEntry(id: 'shared-id'));

      final row = await (db.select(
        db.diaryEntries,
      )..where((t) => t.id.equals('shared-id'))).getSingle();
      expect(row.userId, 'user-b');
      expect(row.productName, 'Plain');
    });
  });

  group('keyOf', () {
    test('is the id of a valid entry', () {
      expect(source.keyOf(remoteEntry(id: 'k1')), 'k1');
    });

    test('is null for JSON that is not an entry', () {
      expect(source.keyOf({'id': 'k1'}), isNull);
      expect(source.keyOf(remoteEntry(meal: '')), isNull);
    });
  });

  group('discard and clear', () {
    test('discard deletes the row of this user only', () async {
      await repository.save(entryOf(id: 'mine'));
      await DriftEntryRepository(db, 'user-b').save(entryOf(id: 'theirs'));

      await source.discard('mine');
      await source.discard('theirs');

      final ids = [
        for (final r in await db.select(db.diaryEntries).get()) r.id,
      ];
      expect(ids, ['theirs']);
    });

    test('clear deletes every entry of this user and no other', () async {
      await repository.saveAll([entryOf(id: 'a'), entryOf(id: 'b')]);
      await DriftEntryRepository(db, 'user-b').save(entryOf(id: 'theirs'));

      await source.clear();

      final ids = [
        for (final r in await db.select(db.diaryEntries).get()) r.id,
      ];
      expect(ids, ['theirs']);
    });
  });

  test(
    'an entry round-trips through pending JSON and applyRemote on another phone',
    () async {
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await repository.save(
        entryOf(snapshot: servingProduct, quantity: 2, unit: EntryUnit.serving),
      );
      final json = (await source.pending(1)).single.json;

      await DriftEntriesSyncSource(other, 'user-a').applyRemote(json);

      final read = await DriftEntryRepository(other, 'user-a').findById('e1');
      expect(read?.snapshot, servingProduct);
      expect(read?.unit, EntryUnit.serving);
      expect(read?.quantity, 2);
    },
  );
}
