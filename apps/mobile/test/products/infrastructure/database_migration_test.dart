import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart';
import 'package:lean_tracker/products/infrastructure/own_products_table.drift.dart';
import 'package:lean_tracker/products/infrastructure/recents_table.drift.dart';

/// The v1 schema as M3 shipped it: diary entries and cached goals, `user_version` 1.
const _v1Schema = [
  '''CREATE TABLE diary_entries (
    id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, entry_date TEXT NOT NULL, meal TEXT NOT NULL,
    product_name TEXT NOT NULL, source TEXT NOT NULL, source_ref TEXT, base_unit TEXT NOT NULL,
    kcal_per100 REAL NOT NULL, protein_per100 REAL NOT NULL, fat_per100 REAL NOT NULL,
    carbs_per100 REAL NOT NULL, quantity REAL NOT NULL, unit TEXT NOT NULL, serving_size REAL,
    updated_at INTEGER NOT NULL, deleted_at INTEGER)''',
  '''CREATE TABLE user_settings (
    user_id TEXT NOT NULL PRIMARY KEY, goal_kcal INTEGER NOT NULL, goal_protein_g INTEGER NOT NULL,
    goal_fat_g INTEGER NOT NULL, goal_carbs_g INTEGER NOT NULL)''',
  "INSERT INTO diary_entries VALUES ('e1', 'user-a', '2026-12-01', 'lunch', 'Rice', 'manual', NULL, 'g', 200, 7, 1, 44, 150, 'g', NULL, 1796000000, NULL)",
  "INSERT INTO user_settings VALUES ('user-a', 2000, 100, 60, 250)",
];

QueryExecutor _v1Database() => NativeDatabase.memory(
  setup: (raw) {
    for (final statement in _v1Schema) {
      raw.execute(statement);
    }
    raw.execute('PRAGMA user_version = 1');
  },
);

void main() {
  test('schema is version 2', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    expect(db.schemaVersion, 2);
  });

  test(
    'upgrading v1 to v2 adds the product tables and keeps the old rows',
    () async {
      final db = AppDatabase(_v1Database());
      addTearDown(db.close);

      // Opening runs onUpgrade. The old tables keep their data...
      final entries = await db.select(db.diaryEntries).get();
      final goals = await db.select(db.cachedGoals).get();
      expect(entries.map((e) => e.id), ['e1']);
      expect(goals.single.goalKcal, 2000);

      // ...and the new tables exist and accept rows.
      await db
          .into(db.ownProducts)
          .insert(
            OwnProductsCompanion.insert(
              id: 'p1',
              userId: 'user-a',
              name: 'Skyr',
              baseUnit: 'g',
              kcalPer100: 63,
              proteinPer100: 11,
              fatPer100: 0.2,
              carbsPer100: 4,
              updatedAt: DateTime.utc(2026, 12, 8),
            ),
          );
      await db
          .into(db.favoriteProducts)
          .insert(
            FavoriteProductsCompanion.insert(
              id: 'f1',
              userId: 'user-a',
              productKey: 'own:p1',
              productSnapshot: '{}',
              updatedAt: DateTime.utc(2026, 12, 8),
            ),
          );
      await db
          .into(db.recentProducts)
          .insert(
            RecentProductsCompanion.insert(
              userId: 'user-a',
              productKey: 'off:5901234123457',
              productSnapshot: '{}',
              lastQuantity: 100,
              lastUnit: 'g',
              lastUsedAt: DateTime.utc(2026, 12, 8),
            ),
          );

      expect((await db.select(db.ownProducts).get()).single.isShared, isFalse);
      expect(await db.select(db.favoriteProducts).get(), hasLength(1));
      expect(await db.select(db.recentProducts).get(), hasLength(1));
    },
  );

  test('a fresh install creates every table', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    expect(await db.select(db.ownProducts).get(), isEmpty);
    expect(await db.select(db.favoriteProducts).get(), isEmpty);
    expect(await db.select(db.recentProducts).get(), isEmpty);
  });
}
