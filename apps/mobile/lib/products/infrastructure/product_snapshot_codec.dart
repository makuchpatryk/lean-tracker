import 'dart:convert';

import '../domain/product.dart';

/// JSON of the `product_snapshot` column of favorites and recents (PRD §13): name, base unit, values
/// per 100 and serving size, plus what is needed to rebuild a [Product]. The column is an untrusted
/// boundary: [decodeSnapshot] returns null for anything that does not parse.
String encodeSnapshot(Product product) => jsonEncode({
  'id': product.id,
  'name': product.name,
  'brand': product.brand,
  'barcode': product.barcode,
  'unit': product.unit.name,
  'kcal': product.kcalPer100,
  'protein': product.proteinPer100,
  'fat': product.fatPer100,
  'carbs': product.carbsPer100,
  'serving': product.servingSize,
});

/// Rebuilds the product a [key] (`off:{barcode}` or `own:{id}`) and its snapshot describe, or null.
Product? decodeSnapshot(String key, String json, DateTime updatedAt) {
  try {
    final data = jsonDecode(json);
    if (data is! Map<String, Object?>) return null;
    final source = key.startsWith('off:')
        ? ProductSource.off
        : key.startsWith('own:')
        ? ProductSource.own
        : null;
    final unit = ProductUnit.values.asNameMap()[data['unit']];
    final name = data['name'];
    if (source == null || unit == null || name is! String) return null;
    double? number(String field) {
      final value = data[field];
      return value is num ? value.toDouble() : null;
    }

    final kcal = number('kcal');
    if (kcal == null) return null;
    return Product(
      id: data['id'] as String? ?? key.substring(key.indexOf(':') + 1),
      source: source,
      name: name,
      brand: data['brand'] as String?,
      barcode: data['barcode'] as String?,
      unit: unit,
      kcalPer100: kcal,
      proteinPer100: number('protein') ?? 0,
      fatPer100: number('fat') ?? 0,
      carbsPer100: number('carbs') ?? 0,
      servingSize: number('serving'),
      updatedAt: updatedAt,
    );
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

/// The stored snapshot as the JSON object sync sends; a stored value that is not one is sent as an empty
/// object.
Map<String, Object?> snapshotJson(String stored) {
  try {
    final data = jsonDecode(stored);
    if (data is Map<String, Object?>) return data;
  } on FormatException {
    // Falls through: the row is sent without a usable snapshot.
  }
  return const {};
}
