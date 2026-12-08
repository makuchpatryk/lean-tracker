/// Public entry of the products module: search, barcode lookup and own products (FR-005, FR-006,
/// FR-008). `app/` reaches the module only through this file (ARCHITECTURE: module boundaries).
library;

export 'application/own_products.dart';
export 'application/product_ports.dart';
export 'domain/product.dart';
export 'domain/product_values.dart';
export 'infrastructure/api_products.dart';
export 'infrastructure/camera_scanner_view.dart';
export 'infrastructure/drift_local_products.dart';
export 'infrastructure/favorites_table.dart';
export 'infrastructure/favorites_table.drift.dart' show favoritesUserKeyIdx;
export 'infrastructure/open_app_settings.dart';
export 'infrastructure/own_products_table.dart';
export 'infrastructure/own_products_table.drift.dart'
    show ownProductsUserBarcodeIdx;
export 'infrastructure/recents_table.dart';
export 'presentation/add_product_screen.dart';
export 'presentation/product_form_screen.dart';
export 'presentation/product_providers.dart';
export 'presentation/scan_screen.dart';
