import '../../kernel/clock.dart';
import '../../kernel/uuid.dart';
import '../domain/product.dart';
import '../domain/product_values.dart';
import 'product_ports.dart';

/// Result of [CreateOwn], [EditOwn] and [ProductFromEntry].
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
  const EditOwn(this._local, this._clock);

  final LocalProducts _local;
  final Clock _clock;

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
          LocalSaved() => OwnProductSaved(updated),
          LocalSaveFailed() => const OwnProductNotSaved(),
        };
    }
  }
}

/// Result of [DeleteOwn].
enum DeleteOwnResult { deleted, notFound, notSaved }

/// Soft-deletes an own product; sync sends the tombstone. Diary entries keep their snapshot (BR-007,
/// FR-008).
class DeleteOwn {
  const DeleteOwn(this._local, this._clock);

  final LocalProducts _local;
  final Clock _clock;

  Future<DeleteOwnResult> call(String id) async {
    final existing = await _local.findOwn(id);
    if (existing == null) return DeleteOwnResult.notFound;
    final now = _clock.now().toUtc();
    final saved = await _local.saveOwn(
      existing.copyWith(deletedAt: now, updatedAt: now),
    );
    if (saved is LocalSaveFailed) return DeleteOwnResult.notSaved;
    return DeleteOwnResult.deleted;
  }
}

/// Turns the values of a diary entry that has no product into a private own product (BR-007, UF-005):
/// "add product" on an entry. The entry itself is not touched. The values go through the same checks as
/// the form, so a value outside the limits comes back as [OwnProductInvalid].
class ProductFromEntry {
  const ProductFromEntry(this._create);

  final CreateOwn _create;

  Future<OwnProductResult> call({
    required String name,
    required ProductUnit unit,
    required double kcalPer100,
    required double proteinPer100,
    required double fatPer100,
    required double carbsPer100,
    double? servingSize,
  }) => _create(
    ProductDraft(
      name: name,
      unit: unit,
      kcal: kcalPer100.toStringAsFixed(1),
      protein: proteinPer100.toStringAsFixed(1),
      fat: fatPer100.toStringAsFixed(1),
      carbs: carbsPer100.toStringAsFixed(1),
      servingSize: servingSize?.toStringAsFixed(1) ?? '',
    ),
  );
}
