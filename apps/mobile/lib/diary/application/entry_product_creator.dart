import '../domain/product_snapshot.dart';

/// Turns the values of an entry that has no product into a private own product ("add product",
/// UF-005). Declared here because the diary must not import the products module (ARCHITECTURE AD3);
/// `app/` plugs in an adapter over the products module.
abstract interface class EntryProductCreator {
  /// True when the product was saved. The entry itself is never changed (BR-007).
  Future<bool> create(ProductSnapshot snapshot);
}
