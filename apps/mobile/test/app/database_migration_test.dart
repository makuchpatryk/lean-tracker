import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';

import 'generated_migrations/schema.dart';
import 'generated_migrations/schema_v2.dart' as v2;
import 'generated_migrations/schema_v3.dart' as v3;
import 'generated_migrations/schema_v4.dart' as v4;
import 'generated_migrations/schema_v5.dart' as v5;

// The migration from the M5 database (v2) to the sync database (v3, D-77), and on to the reminders (v4). The data below is what an M5
// phone holds: entries, own products, favorites (with duplicates, since v2 had no unique key), recents
// and the cached goals.
void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  const entry =
      "INSERT INTO diary_entries (id, user_id, entry_date, meal, product_name, source, source_ref, base_unit, "
      "kcal_per100, protein_per100, fat_per100, carbs_per100, quantity, unit, serving_size, updated_at, deleted_at) "
      "VALUES ('e1', 'u1', '2026-12-01', 'lunch', 'Oats', 'off', NULL, 'g', 370, 13, 7, 60, 80, 'g', NULL, 1796000000, NULL)";
  const product =
      "INSERT INTO own_products (id, user_id, name, brand, barcode, base_unit, kcal_per100, protein_per100, "
      "fat_per100, carbs_per100, serving_size, is_shared, updated_at, deleted_at) "
      "VALUES ('p1', 'u1', 'Skyr', NULL, '12345678', 'g', 63, 11, 0.2, 4, NULL, 0, 1796000000, NULL)";
  String favorite(
    String id,
    String user,
    String key,
    int updated, {
    int? deleted,
  }) =>
      "INSERT INTO favorites (id, user_id, product_key, product_snapshot, updated_at, deleted_at) "
      "VALUES ('$id', '$user', '$key', '{}', $updated, ${deleted ?? 'NULL'})";
  const recent =
      "INSERT INTO recents (user_id, product_key, product_snapshot, last_quantity, last_unit, last_used_at) "
      "VALUES ('u1', 'off:5900000000000', '{}', 150, 'g', 1796000000)";
  const goals =
      "INSERT INTO user_settings (user_id, goal_kcal, goal_protein_g, goal_fat_g, goal_carbs_g) "
      "VALUES ('u1', 2000, 100, 60, 250)";

  Future<AppDatabase> migrated(List<String> statements) async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    for (final statement in statements) {
      await old.customStatement(statement);
    }
    await old.close();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    addTearDown(db.close);
    return db;
  }

  Future<List<Map<String, Object?>>> rows(AppDatabase db, String sql) async => [
    for (final row in await db.customSelect(sql).get()) row.data,
  ];

  test('the migrated schema equals the v4 schema', () async {
    final schema = await verifier.schemaAt(2);
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    await verifier.migrateAndValidate(db, 4);
  });

  test('every row the phone already holds becomes pending (D-77)', () async {
    final db = await migrated([
      entry,
      product,
      favorite('f1', 'u1', 'off:5900000000000', 1796000000),
      recent,
    ]);

    for (final table in [
      'diary_entries',
      'own_products',
      'favorites',
      'recents',
    ]) {
      final pending = await rows(db, 'SELECT pending FROM $table');
      expect(pending, [
        {'pending': 1},
      ], reason: table);
    }
  });

  test(
    'the cached goals are not pending and carry the epoch as their time',
    () async {
      final db = await migrated([goals]);

      final row = (await rows(
        db,
        'SELECT goal_kcal, pending, updated_at FROM user_settings',
      )).single;

      expect(row, {'goal_kcal': 2000, 'pending': 0, 'updated_at': 0});
    },
  );

  test(
    'duplicate favorites collapse to one row per key, the live one first',
    () async {
      final db = await migrated([
        favorite('old-live', 'u1', 'off:5900000000000', 1796000000),
        favorite(
          'newer-tombstone',
          'u1',
          'off:5900000000000',
          1796000500,
          deleted: 1796000500,
        ),
        favorite('other-key', 'u1', 'own:p1', 1796000000),
        favorite(
          'twin-tombstone-old',
          'u1',
          'off:1',
          1796000000,
          deleted: 1796000000,
        ),
        favorite(
          'twin-tombstone-new',
          'u1',
          'off:1',
          1796000900,
          deleted: 1796000900,
        ),
      ]);

      final ids = [
        for (final r in await rows(db, 'SELECT id FROM favorites ORDER BY id'))
          r['id'],
      ];

      expect(ids, ['old-live', 'other-key', 'twin-tombstone-new']);
    },
  );

  test('the favorite key is unique per user after the migration', () async {
    final db = await migrated([
      favorite('f1', 'u1', 'off:5900000000000', 1796000000),
    ]);

    expect(
      () => db.customStatement(
        favorite('f2', 'u1', 'off:5900000000000', 1796000001),
      ),
      throwsA(isA<Exception>()),
    );
    await db.customStatement(
      favorite('f3', 'u2', 'off:5900000000000', 1796000001),
    );
  });

  test(
    'every user with data gets a full pull due and a complete history',
    () async {
      final db = await migrated([
        entry,
        favorite('f1', 'u2', 'off:5900000000000', 1796000000),
      ]);

      final states = await rows(
        db,
        'SELECT user_id, cursor, history_complete, full_pull_pending, initial_pull_done, failed_count '
        'FROM sync_state ORDER BY user_id',
      );

      expect(states, [
        for (final user in ['u1', 'u2'])
          {
            'user_id': user,
            'cursor': 0,
            'history_complete': 1,
            'full_pull_pending': 1,
            'initial_pull_done': 0,
            'failed_count': 0,
          },
      ]);
    },
  );

  test('a phone without any data gets no sync state', () async {
    final db = await migrated([]);

    expect(await rows(db, 'SELECT user_id FROM sync_state'), isEmpty);
  });

  test('the migrated phone has no day fetched on demand', () async {
    final db = await migrated([entry]);

    expect(await rows(db, 'SELECT date FROM sync_fetched_days'), isEmpty);
  });

  test('a fresh install creates the v3 schema directly', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    expect(await rows(db, 'SELECT pending FROM diary_entries'), isEmpty);
    expect(await rows(db, 'SELECT cursor FROM sync_state'), isEmpty);
  });

  test(
    'v3 to v4 adds the empty reminders table and keeps the data (M7)',
    () async {
      final schema = await verifier.schemaAt(3);
      final old = v3.DatabaseAtV3(schema.newConnection());
      await old.customStatement(
        "INSERT INTO user_settings (user_id, goal_kcal, goal_protein_g, goal_fat_g, goal_carbs_g, updated_at, pending) "
        "VALUES ('u1', 2000, 100, 60, 250, 1796000000, 0)",
      );
      await old.close();
      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);

      await verifier.migrateAndValidate(db, 4);

      expect(await rows(db, 'SELECT user_id FROM reminders'), isEmpty);
      expect(await rows(db, 'SELECT goal_kcal FROM user_settings'), [
        {'goal_kcal': 2000},
      ]);
    },
  );

  test(
    'v4 to v5 adds the empty meals table and keeps the entries (BR-005)',
    () async {
      final schema = await verifier.schemaAt(4);
      final old = v4.DatabaseAtV4(schema.newConnection());
      await old.customStatement(
        "INSERT INTO diary_entries (id, user_id, entry_date, meal, product_name, source, base_unit, kcal_per100, protein_per100, fat_per100, carbs_per100, quantity, unit, updated_at, pending) "
        "VALUES ('e1', 'u1', '2026-11-25', 'lunch', 'Oats', 'off', 'g', 370, 13, 7, 60, 80, 'g', 1796000000, 0)",
      );
      await old.close();
      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);

      await verifier.migrateAndValidate(db, 5);

      expect(await rows(db, 'SELECT id FROM meals'), isEmpty);
      expect(await rows(db, 'SELECT meal FROM diary_entries'), [
        {'meal': 'lunch'},
      ]);
    },
  );

  test(
    'v5 to v6 adds the empty Open Food Facts cache and keeps the own products (AD13)',
    () async {
      final schema = await verifier.schemaAt(5);
      final old = v5.DatabaseAtV5(schema.newConnection());
      await old.customStatement(product);
      await old.close();
      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);

      await verifier.migrateAndValidate(db, 6);

      expect(await rows(db, 'SELECT name FROM own_products'), [
        {'name': 'Skyr'},
      ]);
      expect(await rows(db, 'SELECT barcode FROM off_products'), isEmpty);
    },
  );
}
