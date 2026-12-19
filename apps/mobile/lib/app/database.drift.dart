// dart format width=80
// ignore_for_file: type=lint
import 'package:drift/drift.dart' as i0;
import 'package:lean_tracker/diary/infrastructure/diary_entries_table.drift.dart'
    as i1;
import 'package:lean_tracker/diary/infrastructure/meals_table.drift.dart' as i2;
import 'package:lean_tracker/settings/infrastructure/local_goals_table.drift.dart'
    as i3;
import 'package:lean_tracker/products/infrastructure/own_products_table.drift.dart'
    as i4;
import 'package:lean_tracker/products/infrastructure/off_products_table.drift.dart'
    as i5;
import 'package:lean_tracker/products/infrastructure/favorites_table.drift.dart'
    as i6;
import 'package:lean_tracker/products/infrastructure/recents_table.drift.dart'
    as i7;
import 'package:lean_tracker/reminders/infrastructure/reminders_table.drift.dart'
    as i8;
import 'package:lean_tracker/sync/infrastructure/sync_tables.drift.dart' as i9;

abstract class $AppDatabase extends i0.GeneratedDatabase {
  $AppDatabase(i0.QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final i1.$DiaryEntriesTable diaryEntries = i1.$DiaryEntriesTable(this);
  late final i2.$MealsTable meals = i2.$MealsTable(this);
  late final i3.$LocalGoalsTable localGoals = i3.$LocalGoalsTable(this);
  late final i4.$OwnProductsTable ownProducts = i4.$OwnProductsTable(this);
  late final i5.$OffProductsTable offProducts = i5.$OffProductsTable(this);
  late final i6.$FavoriteProductsTable favoriteProducts = i6
      .$FavoriteProductsTable(this);
  late final i7.$RecentProductsTable recentProducts = i7.$RecentProductsTable(
    this,
  );
  late final i8.$RemindersTable reminders = i8.$RemindersTable(this);
  late final i9.$SyncStatesTable syncStates = i9.$SyncStatesTable(this);
  late final i9.$SyncFetchedDaysTable syncFetchedDays = i9
      .$SyncFetchedDaysTable(this);
  @override
  Iterable<i0.TableInfo<i0.Table, Object?>> get allTables =>
      allSchemaEntities.whereType<i0.TableInfo<i0.Table, Object?>>();
  @override
  List<i0.DatabaseSchemaEntity> get allSchemaEntities => [
    diaryEntries,
    meals,
    localGoals,
    ownProducts,
    offProducts,
    favoriteProducts,
    recentProducts,
    reminders,
    syncStates,
    syncFetchedDays,
    i1.diaryEntriesUserDateIdx,
    i4.ownProductsUserBarcodeIdx,
    i5.offProductsUsedAtIdx,
    i6.favoritesUserKeyIdx,
  ];
}

class $AppDatabaseManager {
  final $AppDatabase _db;
  $AppDatabaseManager(this._db);
  i1.$$DiaryEntriesTableTableManager get diaryEntries =>
      i1.$$DiaryEntriesTableTableManager(_db, _db.diaryEntries);
  i2.$$MealsTableTableManager get meals =>
      i2.$$MealsTableTableManager(_db, _db.meals);
  i3.$$LocalGoalsTableTableManager get localGoals =>
      i3.$$LocalGoalsTableTableManager(_db, _db.localGoals);
  i4.$$OwnProductsTableTableManager get ownProducts =>
      i4.$$OwnProductsTableTableManager(_db, _db.ownProducts);
  i5.$$OffProductsTableTableManager get offProducts =>
      i5.$$OffProductsTableTableManager(_db, _db.offProducts);
  i6.$$FavoriteProductsTableTableManager get favoriteProducts =>
      i6.$$FavoriteProductsTableTableManager(_db, _db.favoriteProducts);
  i7.$$RecentProductsTableTableManager get recentProducts =>
      i7.$$RecentProductsTableTableManager(_db, _db.recentProducts);
  i8.$$RemindersTableTableManager get reminders =>
      i8.$$RemindersTableTableManager(_db, _db.reminders);
  i9.$$SyncStatesTableTableManager get syncStates =>
      i9.$$SyncStatesTableTableManager(_db, _db.syncStates);
  i9.$$SyncFetchedDaysTableTableManager get syncFetchedDays =>
      i9.$$SyncFetchedDaysTableTableManager(_db, _db.syncFetchedDays);
}
