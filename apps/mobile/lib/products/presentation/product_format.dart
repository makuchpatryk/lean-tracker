import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../domain/product.dart';

/// Formats product numbers and texts for lists (CODE_QUALITY: DRY, one place that rounds).
class ProductFormat {
  ProductFormat(this.l10n)
    : _whole = NumberFormat.decimalPattern(l10n.localeName),
      _size = NumberFormat('#,##0.#', l10n.localeName);

  final AppLocalizations l10n;
  final NumberFormat _whole;
  final NumberFormat _size;

  String unit(ProductUnit unit) => switch (unit) {
    ProductUnit.g => l10n.unitGram,
    ProductUnit.ml => l10n.unitMl,
  };

  /// "64 kcal / 100 g", plus " · serving 150 g" when the product has a serving size.
  String info(Product product) {
    final base = unit(product.unit);
    final per100 = l10n.per100(_whole.format(product.kcalPer100.round()), base);
    final serving = product.servingSize;
    if (serving == null) return per100;
    return '$per100 · ${l10n.servingInfo(_size.format(serving), base)}';
  }

  /// A number as typed in a form field: no grouping, at most one decimal.
  String fieldText(double value) =>
      NumberFormat('0.#', l10n.localeName).format(value);
}
