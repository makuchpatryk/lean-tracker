import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../diary/diary.dart';
import '../products/products.dart';
import '../reminders/reminders.dart';
import '../settings/settings.dart';
import '../sync/sync.dart';
import 'database.drift.dart';

/// The one device database. Each module owns its tables (ARCHITECTURE AD12); this composes them and
/// hands a [GeneratedDatabase] to each module's adapter.
@DriftDatabase(
  tables: [
    DiaryEntries,
    Meals,
    LocalGoals,
    OwnProducts,
    OffProducts,
    FavoriteProducts,
    RecentProducts,
    Reminders,
    SyncStates,
    SyncFetchedDays,
  ],
)
class AppDatabase extends $AppDatabase {
  /// For tests: pass an in-memory executor.
  AppDatabase(super.e);

  /// The app's database file in the documents directory, opened in a background isolate.
  AppDatabase.open() : super(driftDatabase(name: 'lean_tracker'));

  /// v1: diary entries and cached goals (M2, M3). v2: own products, favorites and recents (M4). v3: sync
  /// (M6): `pending` on every synced table, `updated_at` on the goals, the sync tables. v4: the daily reminder
  /// times (M7). v5: the user's own list of meals (BR-005). v6: the cache of Open Food Facts products (AD13).
  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(ownProducts);
        await m.createIndex(ownProductsUserBarcodeIdx);
        await m.createTable(favoriteProducts);
        await m.createIndex(favoritesUserKeyIdx);
        await m.createTable(recentProducts);
      }
      if (from < 3) await _upgradeToSync(m, hadProducts: from >= 2);
      if (from < 4) await m.createTable(reminders);
      if (from < 5) await m.createTable(meals);
      if (from < 6) {
        await m.createTable(offProducts);
        await m.createIndex(offProductsUsedAtIdx);
      }
    },
  );

  /// v2 to v3 (D-77). Everything the phone holds so far was never sent, so it becomes `pending` and the
  /// first sync pushes it. The goals were cached from the server, so they are not pending and carry the
  /// epoch as their time. Favorites become one row per key. Every user with data gets a `sync_state`
  /// with a full pull due, and with the history marked complete: the phone holds all of its own days,
  /// so they stay readable offline before the first pull.
  Future<void> _upgradeToSync(Migrator m, {required bool hadProducts}) async {
    await m.addColumn(diaryEntries, diaryEntries.pending);
    await m.addColumn(localGoals, localGoals.updatedAt);
    await m.addColumn(localGoals, localGoals.pending);
    if (hadProducts) {
      await m.addColumn(ownProducts, ownProducts.pending);
      await m.addColumn(favoriteProducts, favoriteProducts.pending);
      await m.addColumn(recentProducts, recentProducts.pending);
    }
    await _collapseDuplicateFavorites();
    await customStatement('DROP INDEX IF EXISTS favorites_user_key_idx');
    await m.createIndex(favoritesUserKeyIdx);

    await m.createTable(syncStates);
    await m.createTable(syncFetchedDays);
    await customStatement(
      'INSERT INTO sync_state (user_id, cursor, history_complete, full_pull_pending, initial_pull_done, failed_count) '
      'SELECT user_id, 0, 1, 1, 0, 0 FROM ('
      'SELECT user_id FROM diary_entries UNION SELECT user_id FROM own_products '
      'UNION SELECT user_id FROM favorites UNION SELECT user_id FROM recents '
      'UNION SELECT user_id FROM user_settings)',
    );
  }

  /// Keeps one favorite per user and product key before the key becomes unique: the live row, else the
  /// latest one (the same rule as the server migration 0007).
  Future<void> _collapseDuplicateFavorites() => customStatement(
    'DELETE FROM favorites WHERE id IN ('
    'SELECT id FROM (SELECT id, ROW_NUMBER() OVER ('
    'PARTITION BY user_id, product_key '
    'ORDER BY (deleted_at IS NULL) DESC, updated_at DESC, id) AS rn FROM favorites) WHERE rn > 1)',
  );
}
