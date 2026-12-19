import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kernel/clock.dart';
import '../../kernel/uuid.dart';
import '../application/lookup_barcode.dart';
import '../application/own_products.dart';
import '../application/product_ports.dart';
import '../application/record_recent.dart';
import '../application/search_products.dart';
import '../application/toggle_favorite.dart';
import '../domain/product.dart';
import '../domain/recent_product.dart';

/// Override points (ARCHITECTURE AD9): `app/` plugs in the real adapters, tests plug in fakes. A
/// provider that is not overridden fails loudly instead of running with a hidden default.
final localProductsProvider = Provider<LocalProducts>(
  (ref) => throw UnimplementedError(
    'Override localProductsProvider in the ProviderScope.',
  ),
);

final favoritesStoreProvider = Provider<FavoritesStore>(
  (ref) => throw UnimplementedError(
    'Override favoritesStoreProvider in the ProviderScope.',
  ),
);

final recentsStoreProvider = Provider<RecentsStore>(
  (ref) => throw UnimplementedError(
    'Override recentsStoreProvider in the ProviderScope.',
  ),
);

/// The device cache of Open Food Facts products (AD13). `app/` plugs in the Drift adapter of the signed-in
/// user and clears it when the local data is wiped.
final offProductCacheProvider = Provider<OffProductCache>(
  (ref) => throw UnimplementedError(
    'Override offProductCacheProvider in the ProviderScope.',
  ),
);

final productsApiProvider = Provider<ProductsApi>(
  (ref) => throw UnimplementedError(
    'Override productsApiProvider in the ProviderScope.',
  ),
);

final productsClockProvider = Provider<Clock>(
  (ref) => throw UnimplementedError(
    'Override productsClockProvider in the ProviderScope.',
  ),
);

final productsUuidProvider = Provider<Uuid>(
  (ref) => throw UnimplementedError(
    'Override productsUuidProvider in the ProviderScope.',
  ),
);

/// Builds the camera preview. The camera plugin lives in `infrastructure`; `app/` plugs its widget in
/// here (see `cameraScannerView`), so screens never import the plugin.
typedef ScannerViewBuilder =
    Widget Function(
      BuildContext context, {
      required void Function(String code) onCode,
      required WidgetBuilder permissionDenied,
      required WidgetBuilder unavailable,
    });

final scannerViewBuilderProvider = Provider<ScannerViewBuilder>(
  (ref) => throw UnimplementedError(
    'Override scannerViewBuilderProvider in the ProviderScope.',
  ),
);

/// Opens the app's page in the system settings, for the denied-camera message (BP-001).
final openSystemSettingsProvider = Provider<Future<void> Function()>(
  (ref) => throw UnimplementedError(
    'Override openSystemSettingsProvider in the ProviderScope.',
  ),
);

final searchProductsProvider = Provider(
  (ref) => SearchProducts(
    ref.watch(localProductsProvider),
    ref.watch(productsApiProvider),
    ref.watch(offProductCacheProvider),
    ref.watch(productsClockProvider),
  ),
);

final lookupBarcodeProvider = Provider(
  (ref) => LookupBarcode(
    ref.watch(localProductsProvider),
    ref.watch(productsApiProvider),
    ref.watch(offProductCacheProvider),
    ref.watch(productsClockProvider),
  ),
);

final createOwnProvider = Provider(
  (ref) => CreateOwn(
    ref.watch(localProductsProvider),
    ref.watch(productsClockProvider),
    ref.watch(productsUuidProvider),
  ),
);

/// Who is told when an own product changes or is deleted. `app/` plugs in the diary; without an override
/// nobody is told.
final ownProductListenerProvider = Provider<OwnProductListener>(
  (ref) => const NoOwnProductListener(),
);

final editOwnProvider = Provider(
  (ref) => EditOwn(
    ref.watch(localProductsProvider),
    ref.watch(productsClockProvider),
    ref.watch(ownProductListenerProvider),
  ),
);

final deleteOwnProvider = Provider(
  (ref) => DeleteOwn(
    ref.watch(localProductsProvider),
    ref.watch(productsClockProvider),
    ref.watch(ownProductListenerProvider),
  ),
);

/// An own product by id, for the edit form. Auto-disposed, so reopening reads the stored product.
final ownProductProvider = FutureProvider.autoDispose.family(
  (ref, String id) => ref.watch(localProductsProvider).findOwn(id),
);

final toggleFavoriteProvider = Provider(
  (ref) => ToggleFavorite(
    ref.watch(favoritesStoreProvider),
    ref.watch(productsClockProvider),
    ref.watch(productsUuidProvider),
  ),
);

final recordRecentProvider = Provider(
  (ref) => RecordRecent(
    ref.watch(recentsStoreProvider),
    ref.watch(productsClockProvider),
    ref.watch(offProductCacheProvider),
  ),
);

/// The favorites, live (FR-009).
final favoritesProvider = StreamProvider.autoDispose<List<Product>>(
  (ref) => ref.watch(favoritesStoreProvider).watchFavorites(),
);

/// The recents, last used first, live (FR-009).
final recentsProvider = StreamProvider.autoDispose<List<RecentProduct>>(
  (ref) => ref.watch(recentsStoreProvider).watchRecents(),
);

/// Whether the product with this key is a favorite, live: the star state.
final isFavoriteProvider = StreamProvider.autoDispose.family<bool, String>(
  (ref, key) => ref.watch(favoritesStoreProvider).watchIsFavorite(key),
);
