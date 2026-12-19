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

  /// Quantity of a diary entry, with at most one decimal (BR-003); held equal to the SyncEntry schema.
  static const double quantityMin = 0.1;
  static const double quantityMax = 10000;
  static const int quantityDecimals = 1;

  /// Sync (FR-013): at most 500 records in one push and 500 on one pull or entries page; held equal to
  /// the SyncPush and SyncChanges schemas.
  static const int syncPushMax = 500;
  static const int syncPageMax = 500;

  /// Per-user caps the API enforces on sync (SEC1): rows one user may hold (deleted rows counted) and pushes
  /// per minute; held equal to `x-user-limits` of the SyncPush schema. The app does not enforce them: a refused
  /// push keeps its pending rows.
  static const int syncEntriesMax = 10000;
  static const int syncOwnProductsMax = 2000;
  static const int syncFavoritesMax = 2000;
  static const int syncMealsMax = 100;
  static const int syncPushPerMinute = 20;

  /// Meals of a user (BR-005): 1 to 10 live meals, a name of 1 to 40 characters, a meal id of 1 to 64
  /// characters and a position 0-999; the id, name and position are held equal to the SyncMeal schema.
  static const int mealsMin = 1;
  static const int mealsMax = 10;
  static const int mealIdMin = 1;
  static const int mealIdMax = 64;
  static const int mealNameMin = 1;
  static const int mealNameMax = 40;
  static const int mealPositionMin = 0;
  static const int mealPositionMax = 999;

  /// A favorite's or recent's product key (`off:{barcode}` or `own:{id}`), 5-80 characters.
  static const int productKeyMin = 5;
  static const int productKeyMax = 80;

  /// Shortest password Supabase Auth accepts (FR-001, D-41). App-side only: it is an Auth setting, not
  /// part of the API contract.
  static const int passwordMinLength = 8;
}
