import 'package:flutter/widgets.dart';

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

/// The values of an entry typed in by hand, for the form that changes them.
ProductValues valuesOfSnapshot(ProductSnapshot snapshot) => ProductValues(
  name: snapshot.name,
  unit: _productUnit(snapshot.baseUnit),
  kcalPer100: snapshot.kcalPer100,
  proteinPer100: snapshot.proteinPer100,
  fatPer100: snapshot.fatPer100,
  carbsPer100: snapshot.carbsPer100,
  servingSize: snapshot.servingSize,
);

BaseUnit _baseUnit(ProductUnit unit) => switch (unit) {
  ProductUnit.g => BaseUnit.g,
  ProductUnit.ml => BaseUnit.ml,
};

ProductUnit _productUnit(BaseUnit unit) => switch (unit) {
  BaseUnit.g => ProductUnit.g,
  BaseUnit.ml => ProductUnit.ml,
};

/// The products module's [OwnProductListener] over the diary's [DetachProduct]: an own product that
/// changed or was deleted no longer matches the entries logged from it, so they become entries typed in
/// by hand (BR-007). A failure is kept here: the product change has already happened.
class DetachingProductListener implements OwnProductListener {
  const DetachingProductListener(this._detach);

  final DetachProduct _detach;

  @override
  Future<void> valuesChanged(String productId) async {
    await _detach(productId);
  }

  @override
  Future<void> deleted(String productId) async {
    await _detach(productId);
  }
}

/// The diary's [EntryUsageRecorder] port over the products module's [RecordRecent]: turns the snapshot
/// of a saved entry back into the product it came from (FR-009).
class ProductsUsageRecorder implements EntryUsageRecorder {
  const ProductsUsageRecorder(this._recordRecent);

  final RecordRecent _recordRecent;

  @override
  Future<void> record(
    ProductSnapshot snapshot,
    double quantity,
    EntryUnit unit,
  ) async {
    final product = _productOfSnapshot(snapshot);
    // Food typed in by hand has no key; the diary does not send it, and a missing reference is skipped.
    if (product == null) return;
    // The result is a value the diary does not need: the entry is saved either way (Q3).
    await _recordRecent(
      product,
      quantity: quantity,
      unit: switch (unit) {
        EntryUnit.g => RecentUnit.g,
        EntryUnit.ml => RecentUnit.ml,
        EntryUnit.serving => RecentUnit.serving,
      },
    );
  }
}

/// The inverse of [snapshotOfProduct]: `source_ref` is the id of an own product and the barcode of an
/// Open Food Facts one (PRD §13). Null for a snapshot with no reference.
Product? _productOfSnapshot(ProductSnapshot snapshot) {
  final ref = snapshot.sourceRef;
  final source = switch (snapshot.source) {
    EntrySource.off => ProductSource.off,
    EntrySource.own => ProductSource.own,
    EntrySource.manual => null,
  };
  if (ref == null || source == null) return null;
  return Product(
    id: ref,
    source: source,
    name: snapshot.name,
    barcode: source == ProductSource.off ? ref : null,
    unit: _productUnit(snapshot.baseUnit),
    kcalPer100: snapshot.kcalPer100,
    proteinPer100: snapshot.proteinPer100,
    fatPer100: snapshot.fatPer100,
    carbsPer100: snapshot.carbsPer100,
    servingSize: snapshot.servingSize,
    // Not stored in the recents snapshot; the store stamps the use time itself.
    updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  );
}

/// The star for the quantity form of an entry (FR-009): the diary's [FavoriteStarBuilder] over the
/// products module's [FavoriteStar]. Null for food typed in by hand, which has no product to mark.
Widget? favoriteStarFor(ProductSnapshot snapshot) {
  final product = _productOfSnapshot(snapshot);
  return product == null ? null : FavoriteStar(product: product);
}
