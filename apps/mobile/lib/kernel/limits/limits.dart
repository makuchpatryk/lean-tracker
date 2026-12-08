/// Rule values the app enforces. The goal and product ranges are mirrored from the API (apps/api/internal/kernel/limits)
/// and held equal to `openapi.yaml` by test/kernel/limits_contract_test.dart (ARCHITECTURE AD6).
abstract final class Limits {
  /// Daily energy goal in kcal (BR-003).
  static const int goalKcalMin = 500;
  static const int goalKcalMax = 10000;

  /// Daily protein, fat and carbohydrate goals in grams (BR-003).
  static const int goalMacroMin = 0;
  static const int goalMacroMax = 1000;

  /// Product fields (FR-008): name 1-120 and brand up to 80 characters, barcode 8-13 digits, kcal
  /// 0-9999, protein, fat and carbs 0-100 per 100 g/ml, serving size 0.1-10000.
  static const int productNameMin = 1;
  static const int productNameMax = 120;
  static const int productBrandMax = 80;
  static const int barcodeMin = 8;
  static const int barcodeMax = 13;
  static const double productKcalMin = 0;
  static const double productKcalMax = 9999;
  static const double productMacroMin = 0;
  static const double productMacroMax = 100;
  static const double servingSizeMin = 0.1;
  static const double servingSizeMax = 10000;

  /// Name search query length (FR-006) and the most results the API returns.
  static const int searchQueryMin = 2;
  static const int searchQueryMax = 30;
  static const int searchResultLimit = 30;

  /// Quantity of a diary entry, with at most one decimal (BR-003). App-side for now like
  /// [passwordMinLength]: the contract has no diary schema until M6, when these become AD6-checked.
  static const double quantityMin = 0.1;
  static const double quantityMax = 10000;
  static const int quantityDecimals = 1;

  /// Shortest password Supabase Auth accepts (FR-001, D-41). App-side only: it is an Auth setting, not
  /// part of the API contract.
  static const int passwordMinLength = 8;
}
