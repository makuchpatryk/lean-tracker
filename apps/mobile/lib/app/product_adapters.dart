import '../diary/diary.dart';
import '../products/products.dart';

/// Where the diary and the products module meet. Neither imports the other (ARCHITECTURE AD3): the
/// composition root converts between their types.

/// The values a diary entry copies from [product] (BR-007). `source_ref` is the barcode of an Open Food
/// Facts product and the id of an own product (PRD §13).
ProductSnapshot snapshotOfProduct(Product product) => ProductSnapshot(
  name: product.name,
  baseUnit: _baseUnit(product.unit),
  kcalPer100: product.kcalPer100,
  proteinPer100: product.proteinPer100,
  fatPer100: product.fatPer100,
  carbsPer100: product.carbsPer100,
  servingSize: product.servingSize,
  source: switch (product.source) {
    ProductSource.off => EntrySource.off,
    ProductSource.own => EntrySource.own,
  },
  sourceRef: switch (product.source) {
    ProductSource.off => product.barcode,
    ProductSource.own => product.id,
  },
);

/// The snapshot of food typed in without a product: source `manual`, no reference (BR-008).
ProductSnapshot snapshotOfValues(ProductValues values) => ProductSnapshot(
  name: values.name,
  baseUnit: _baseUnit(values.unit),
  kcalPer100: values.kcalPer100,
  proteinPer100: values.proteinPer100,
  fatPer100: values.fatPer100,
  carbsPer100: values.carbsPer100,
  servingSize: values.servingSize,
  source: EntrySource.manual,
);

BaseUnit _baseUnit(ProductUnit unit) => switch (unit) {
  ProductUnit.g => BaseUnit.g,
  ProductUnit.ml => BaseUnit.ml,
};

ProductUnit _productUnit(BaseUnit unit) => switch (unit) {
  BaseUnit.g => ProductUnit.g,
  BaseUnit.ml => ProductUnit.ml,
};

/// The diary's [EntryProductCreator] port over the products module's [ProductFromEntry].
class ProductsEntryCreator implements EntryProductCreator {
  const ProductsEntryCreator(this._fromEntry);

  final ProductFromEntry _fromEntry;

  @override
  Future<bool> create(ProductSnapshot snapshot) async {
    final result = await _fromEntry(
      name: snapshot.name,
      unit: _productUnit(snapshot.baseUnit),
      kcalPer100: snapshot.kcalPer100,
      proteinPer100: snapshot.proteinPer100,
      fatPer100: snapshot.fatPer100,
      carbsPer100: snapshot.carbsPer100,
      servingSize: snapshot.servingSize,
    );
    return result is OwnProductSaved;
  }
}
