import 'package:drift/drift.dart';

/// Device table of favorite products (PRD §13 `favorites`). `product_key` is `off:{barcode}` or
/// `own:{product_id}`; the snapshot (JSON: name, base unit, values per 100, serving size) keeps the
/// favorite usable after the product is deleted or hidden at the source.
@DataClassName('FavoriteRow')
@TableIndex(name: 'favorites_user_key_idx', columns: {#userId, #productKey})
class FavoriteProducts extends Table {
  @override
  String get tableName => 'favorites';

  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get productKey => text()();
  TextColumn get productSnapshot => text()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
