import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../diary/diary.dart';
import '../products/products.dart';
import '../settings/settings.dart';
import 'database.drift.dart';

/// The one device database. Each module owns its tables (ARCHITECTURE AD12); this composes them and
/// hands a [GeneratedDatabase] to each module's adapter.
@DriftDatabase(
  tables: [
    DiaryEntries,
    CachedGoals,
    OwnProducts,
    FavoriteProducts,
    RecentProducts,
  ],
)
class AppDatabase extends $AppDatabase {
  /// For tests: pass an in-memory executor.
  AppDatabase(super.e);

  /// The app's database file in the documents directory, opened in a background isolate.
  AppDatabase.open() : super(driftDatabase(name: 'lean_tracker'));

  /// v1: diary entries and cached goals (M2, M3). v2: own products, favorites and recents (M4). Later
  /// milestones add their tables as v3+ with another `onUpgrade` step.
  @override
  int get schemaVersion => 2;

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
    },
  );
}
