// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/diary/infrastructure/diary_entries_table.drift.dart'
    as i1;
import 'package:lean_tracker/settings/infrastructure/local_goals_table.drift.dart'
    as i2;
import 'package:lean_tracker/products/infrastructure/own_products_table.drift.dart'
    as i3;
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart'
    as i4;
import 'package:lean_tracker/products/infrastructure/recents_table.drift.dart'
    as i5;
import 'package:lean_tracker/reminders/infrastructure/reminders_table.drift.dart'
    as i6;
import 'package:lean_tracker/sync/infrastructure/sync_tables.drift.dart' as i7;

abstract class $AppDatabase extends i0.GeneratedDatabase {
  $AppDatabase(i0.QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final i1.$DiaryEntriesTable diaryEntries = i1.$DiaryEntriesTable(this);
  late final i2.$LocalGoalsTable localGoals = i2.$LocalGoalsTable(this);
  late final i3.$OwnProductsTable ownProducts = i3.$OwnProductsTable(this);
  late final i4.$FavoriteProductsTable favoriteProducts = i4
      .$FavoriteProductsTable(this);
  late final i5.$RecentProductsTable recentProducts = i5.$RecentProductsTable(
    this,
  );
  late final i6.$RemindersTable reminders = i6.$RemindersTable(this);
  late final i7.$SyncStatesTable syncStates = i7.$SyncStatesTable(this);
  late final i7.$SyncFetchedDaysTable syncFetchedDays = i7
      .$SyncFetchedDaysTable(this);
  @override
  Iterable<i0.TableInfo<i0.Table, Object?>> get allTables =>
      allSchemaEntities.whereType<i0.TableInfo<i0.Table, Object?>>();
  @override
  List<i0.DatabaseSchemaEntity> get allSchemaEntities => [
    diaryEntries,
    localGoals,
    ownProducts,
    favoriteProducts,
    recentProducts,
    reminders,
    syncStates,
    syncFetchedDays,
    i1.diaryEntriesUserDateIdx,
    i3.ownProductsUserBarcodeIdx,
    i4.favoritesUserKeyIdx,
  ];
}

class $AppDatabaseManager {
  final $AppDatabase _db;
  $AppDatabaseManager(this._db);
  i1.$$DiaryEntriesTableTableManager get diaryEntries =>
      i1.$$DiaryEntriesTableTableManager(_db, _db.diaryEntries);
  i2.$$LocalGoalsTableTableManager get localGoals =>
      i2.$$LocalGoalsTableTableManager(_db, _db.localGoals);
  i3.$$OwnProductsTableTableManager get ownProducts =>
      i3.$$OwnProductsTableTableManager(_db, _db.ownProducts);
  i4.$$FavoriteProductsTableTableManager get favoriteProducts =>
      i4.$$FavoriteProductsTableTableManager(_db, _db.favoriteProducts);
  i5.$$RecentProductsTableTableManager get recentProducts =>
      i5.$$RecentProductsTableTableManager(_db, _db.recentProducts);
  i6.$$RemindersTableTableManager get reminders =>
      i6.$$RemindersTableTableManager(_db, _db.reminders);
  i7.$$SyncStatesTableTableManager get syncStates =>
      i7.$$SyncStatesTableTableManager(_db, _db.syncStates);
  i7.$$SyncFetchedDaysTableTableManager get syncFetchedDays =>
      i7.$$SyncFetchedDaysTableTableManager(_db, _db.syncFetchedDays);
}
