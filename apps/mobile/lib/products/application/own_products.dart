import '../../kernel/clock.dart';
import '../../kernel/uuid.dart';
import '../domain/product.dart';
import '../domain/product_values.dart';
import 'product_ports.dart';

/// Told when an own product changes or goes, so that whoever copied its values can let go of it. Declared
/// here because the products module must not know the diary (ARCHITECTURE AD3); `app/` plugs in an
/// adapter. A listener never fails the change that told it: it answers nothing and keeps its errors.
abstract interface class OwnProductListener {
  /// The name, unit, energy, macros or serving size of [productId] changed.
  Future<void> valuesChanged(String productId);

  /// The product [productId] was deleted.
  Future<void> deleted(String productId);
}

/// The listener for an app that has nobody to tell.
class NoOwnProductListener implements OwnProductListener {
  const NoOwnProductListener();

  @override
  Future<void> valuesChanged(String productId) async {}

  @override
  Future<void> deleted(String productId) async {}
}

/// Result of [CreateOwn] and [EditOwn].
sealed class OwnProductResult {
  const OwnProductResult();
}

final class OwnProductSaved extends OwnProductResult {
  const OwnProductSaved(this.product);

  final Product product;
}

/// A field failed validation (FR-008) or the barcode is already one of the user's products.
final class OwnProductInvalid extends OwnProductResult {
  const OwnProductInvalid(this.errors);

  final Map<ProductField, ProductError> errors;
}

/// The product could not be written to the device; nothing changed.
final class OwnProductNotSaved extends OwnProductResult {
  const OwnProductNotSaved();
}

/// Raw text of the own-product form (FR-008). [isShared] is off unless the user switches it on (BR-009).
final class ProductDraft {
  const ProductDraft({
    required this.name,
    required this.unit,
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
    this.brand = '',
    this.barcode = '',
    this.servingSize = '',
    this.isShared = false,
  });

  final String name;
  final String brand;
  final String barcode;
  final ProductUnit unit;
  final String kcal;
  final String protein;
  final String fat;
  final String carbs;
  final String servingSize;
  final bool isShared;
}

/// Checks the raw form text against the limits of FR-008 (see [validateProduct]).
ProductValidation validateDraft(ProductDraft d) => validateProduct(
  name: d.name,
  brand: d.brand,
  barcode: d.barcode,
  unit: d.unit,
  kcal: d.kcal,
  protein: d.protein,
  fat: d.fat,
  carbs: d.carbs,
  servingSize: d.servingSize,
);

/// True when another live own product of the user has [barcode] (D-68: unique per owner).
Future<bool> _barcodeTaken(
  LocalProducts local,
  String? barcode, {
  String? exceptId,
}) async {
  if (barcode == null) return false;
  final same = await local.ownWithBarcode(barcode);
  return same.any((p) => p.id != exceptId);
}

/// Creates an own product: private unless the user shares it (FR-008, BR-009). It is saved on the device
/// only, so it works offline (BR-014); sync sends it to the server (FR-013).
class CreateOwn {
  const CreateOwn(this._local, this._clock, this._uuid);

  final LocalProducts _local;
  final Clock _clock;
  final Uuid _uuid;

  Future<OwnProductResult> call(ProductDraft draft) async {
    switch (validateDraft(draft)) {
      case ProductInvalid(:final errors):
        return OwnProductInvalid(errors);
      case ProductValid(:final values):
        if (await _barcodeTaken(_local, values.barcode)) {
          return const OwnProductInvalid({
            ProductField.barcode: ProductError.duplicateBarcode,
          });
        }
        final product = _ownProduct(
          _uuid.v4(),
          values,
          draft.isShared,
          _clock.now().toUtc(),
        );
        return switch (await _local.saveOwn(product)) {
          LocalSaved() => OwnProductSaved(product),
          LocalSaveFailed() => const OwnProductNotSaved(),
        };
    }
  }
}

Product _ownProduct(
  String id,
  ProductValues v,
  bool isShared,
  DateTime updatedAt,
) => Product(
  id: id,
  source: ProductSource.own,
  name: v.name,
  brand: v.brand,
  barcode: v.barcode,
  unit: v.unit,
  kcalPer100: v.kcalPer100,
  proteinPer100: v.proteinPer100,
  fatPer100: v.fatPer100,
  carbsPer100: v.carbsPer100,
  servingSize: v.servingSize,
  isShared: isShared,
  isMine: true,
  updatedAt: updatedAt,
);

/// Edits an own product of the user; the id and the author stay (BR-009).
class EditOwn {
  const EditOwn(
    this._local,
    this._clock, [
    this._listener = const NoOwnProductListener(),
  ]);

  final LocalProducts _local;
  final Clock _clock;
  final OwnProductListener _listener;

  /// Null when the product is not one of the user's live own products.
  Future<OwnProductResult?> call(String id, ProductDraft draft) async {
    final existing = await _local.findOwn(id);
    if (existing == null) return null;
    switch (validateDraft(draft)) {
      case ProductInvalid(:final errors):
        return OwnProductInvalid(errors);
      case ProductValid(:final values):
        if (await _barcodeTaken(_local, values.barcode, exceptId: id)) {
          return const OwnProductInvalid({
            ProductField.barcode: ProductError.duplicateBarcode,
          });
        }
        final updated = _ownProduct(
          existing.id,
          values,
          draft.isShared,
          _clock.now().toUtc(),
        );
        return switch (await _local.saveOwn(updated)) {
          LocalSaved() => await _saved(existing, updated),
          LocalSaveFailed() => const OwnProductNotSaved(),
        };
    }
  }

  /// Tells the listener when what a diary entry copies (name, unit, values per 100, serving size) changed;
  /// the brand, barcode and sharing are not copied.
  Future<OwnProductResult> _saved(Product before, Product after) async {
    if (_copiedValuesDiffer(before, after)) {
      await _listener.valuesChanged(after.id);
    }
    return OwnProductSaved(after);
  }
}

bool _copiedValuesDiffer(Product a, Product b) =>
    a.name != b.name ||
    a.unit != b.unit ||
    a.kcalPer100 != b.kcalPer100 ||
    a.proteinPer100 != b.proteinPer100 ||
    a.fatPer100 != b.fatPer100 ||
    a.carbsPer100 != b.carbsPer100 ||
    a.servingSize != b.servingSize;

/// Result of [DeleteOwn].
enum DeleteOwnResult { deleted, notFound, notSaved }

/// Soft-deletes an own product; sync sends the tombstone. Diary entries keep their snapshot (BR-007,
/// FR-008).
class DeleteOwn {
  const DeleteOwn(
    this._local,
    this._clock, [
    this._listener = const NoOwnProductListener(),
  ]);

  final LocalProducts _local;
  final Clock _clock;
  final OwnProductListener _listener;

  Future<DeleteOwnResult> call(String id) async {
    final existing = await _local.findOwn(id);
    if (existing == null) return DeleteOwnResult.notFound;
    final now = _clock.now().toUtc();
    final saved = await _local.saveOwn(
      existing.copyWith(deletedAt: now, updatedAt: now),
    );
    if (saved is LocalSaveFailed) return DeleteOwnResult.notSaved;
    await _listener.deleted(id);
    return DeleteOwnResult.deleted;
  }
}
