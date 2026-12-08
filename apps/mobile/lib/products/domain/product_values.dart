import '../../kernel/limits/limits.dart';
import 'product.dart';

/// A field of the own-product form.
enum ProductField {
  name,
  brand,
  barcode,
  kcal,
  protein,
  fat,
  carbs,
  servingSize,
}

/// Why a field is invalid (FR-008). The UI maps each to a text in the ARB files.
enum ProductError {
  required,
  tooLong,
  notANumber,
  outOfRange,
  invalidBarcode,

  /// The user already has a product with this barcode.
  duplicateBarcode,
}

/// The validated data of a product, as a user enters it (FR-008). Build one with [validateProduct].
final class ProductValues {
  const ProductValues({
    required this.name,
    required this.unit,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.fatPer100,
    required this.carbsPer100,
    this.brand,
    this.barcode,
    this.servingSize,
  });

  final String name;
  final String? brand;
  final String? barcode;
  final ProductUnit unit;
  final double kcalPer100;
  final double proteinPer100;
  final double fatPer100;
  final double carbsPer100;
  final double? servingSize;
}

/// Result of [validateProduct].
sealed class ProductValidation {
  const ProductValidation();
}

final class ProductValid extends ProductValidation {
  const ProductValid(this.values);

  final ProductValues values;
}

final class ProductInvalid extends ProductValidation {
  const ProductInvalid(this.errors);

  final Map<ProductField, ProductError> errors;
}

final _decimalPattern = RegExp(r'^\d+([.,]\d+)?$');
final _barcodePattern = RegExp(r'^\d+$');

/// True when [code] is 8 to 13 digits, the barcode shape of FR-005 and FR-008.
bool isBarcode(String code) =>
    _barcodePattern.hasMatch(code) &&
    code.length >= Limits.barcodeMin &&
    code.length <= Limits.barcodeMax;

/// Validates raw form text against the limits of FR-008 and BR-008: name 1-120 characters, brand up to
/// 80, barcode 8-13 digits, kcal 0-9999, protein, fat and carbs 0-100, serving size 0.1-10000. Empty
/// brand, barcode and serving size mean "none". `,` and `.` both work as the decimal separator, and
/// values are rounded to one decimal like the server stores them.
ProductValidation validateProduct({
  required String name,
  required String brand,
  required String barcode,
  required ProductUnit unit,
  required String kcal,
  required String protein,
  required String fat,
  required String carbs,
  required String servingSize,
}) {
  final errors = <ProductField, ProductError>{};

  final cleanName = name.trim();
  if (cleanName.runes.length < Limits.productNameMin) {
    errors[ProductField.name] = ProductError.required;
  } else if (cleanName.runes.length > Limits.productNameMax) {
    errors[ProductField.name] = ProductError.tooLong;
  }

  final cleanBrand = brand.trim();
  if (cleanBrand.runes.length > Limits.productBrandMax) {
    errors[ProductField.brand] = ProductError.tooLong;
  }

  final cleanBarcode = barcode.trim();
  if (cleanBarcode.isNotEmpty && !isBarcode(cleanBarcode)) {
    errors[ProductField.barcode] = ProductError.invalidBarcode;
  }

  double? number(
    ProductField field,
    String raw,
    double min,
    double max, {
    required bool optional,
  }) {
    final text = raw.trim();
    if (text.isEmpty) {
      if (!optional) errors[field] = ProductError.required;
      return null;
    }
    if (!_decimalPattern.hasMatch(text)) {
      errors[field] = ProductError.notANumber;
      return null;
    }
    final value = _roundToOneDecimal(double.parse(text.replaceFirst(',', '.')));
    if (value < min || value > max) {
      errors[field] = ProductError.outOfRange;
      return null;
    }
    return value;
  }

  final kcalValue = number(
    ProductField.kcal,
    kcal,
    Limits.productKcalMin,
    Limits.productKcalMax,
    optional: false,
  );
  final proteinValue = number(
    ProductField.protein,
    protein,
    Limits.productMacroMin,
    Limits.productMacroMax,
    optional: false,
  );
  final fatValue = number(
    ProductField.fat,
    fat,
    Limits.productMacroMin,
    Limits.productMacroMax,
    optional: false,
  );
  final carbsValue = number(
    ProductField.carbs,
    carbs,
    Limits.productMacroMin,
    Limits.productMacroMax,
    optional: false,
  );
  final servingValue = number(
    ProductField.servingSize,
    servingSize,
    Limits.servingSizeMin,
    Limits.servingSizeMax,
    optional: true,
  );

  if (errors.isNotEmpty) return ProductInvalid(errors);
  // No errors, so every required number parsed and is not null.
  return ProductValid(
    ProductValues(
      name: cleanName,
      brand: cleanBrand.isEmpty ? null : cleanBrand,
      barcode: cleanBarcode.isEmpty ? null : cleanBarcode,
      unit: unit,
      kcalPer100: kcalValue!,
      proteinPer100: proteinValue!,
      fatPer100: fatValue!,
      carbsPer100: carbsValue!,
      servingSize: servingValue,
    ),
  );
}

double _roundToOneDecimal(double value) => (value * 10).round() / 10;
