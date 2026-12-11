import 'package:drift/drift.dart';

import 'own_products_table.drift.dart';

/// Whether a favorite or recent with [productKey] may be shown or found. The key of an own product
/// (`own:{id}`) is hidden when this device holds that product as deleted, because the product is gone
/// on every device and an entry made from the old key would point at nothing (D-77). Other keys, and
/// `own:` keys of products this device does not hold (another user's shared product), stay visible.
Expression<bool> notOfDeletedOwnProduct(
  GeneratedDatabase db,
  String userId,
  Expression<String> productKey,
) {
  final own = $OwnProductsTable(db);
  final deleted = db.selectOnly(own)
    ..addColumns([own.id])
    ..where(
      own.userId.equals(userId) &
          own.deletedAt.isNotNull() &
          own.id.equalsExp(productKey.substr(5)),
    );
  return productKey.like('own:%').not() | notExistsQuery(deleted);
}
