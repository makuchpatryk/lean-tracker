import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kernel/clock.dart';
import '../../kernel/uuid.dart';
import '../application/lookup_barcode.dart';
import '../application/own_products.dart';
import '../application/product_ports.dart';
import '../application/search_products.dart';

/// Override points (ARCHITECTURE AD9): `app/` plugs in the real adapters, tests plug in fakes. A
/// provider that is not overridden fails loudly instead of running with a hidden default.
final localProductsProvider = Provider<LocalProducts>(
  (ref) => throw UnimplementedError(
    'Override localProductsProvider in the ProviderScope.',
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
  ),
);

final lookupBarcodeProvider = Provider(
  (ref) => LookupBarcode(
    ref.watch(localProductsProvider),
    ref.watch(productsApiProvider),
  ),
);

final createOwnProvider = Provider(
  (ref) => CreateOwn(
    ref.watch(localProductsProvider),
    ref.watch(productsApiProvider),
    ref.watch(productsClockProvider),
    ref.watch(productsUuidProvider),
  ),
);

final editOwnProvider = Provider(
  (ref) => EditOwn(
    ref.watch(localProductsProvider),
    ref.watch(productsApiProvider),
    ref.watch(productsClockProvider),
  ),
);

final deleteOwnProvider = Provider(
  (ref) => DeleteOwn(
    ref.watch(localProductsProvider),
    ref.watch(productsApiProvider),
    ref.watch(productsClockProvider),
  ),
);

final productFromEntryProvider = Provider(
  (ref) => ProductFromEntry(ref.watch(createOwnProvider)),
);

/// An own product by id, for the edit form. Auto-disposed, so reopening reads the stored product.
final ownProductProvider = FutureProvider.autoDispose.family(
  (ref, String id) => ref.watch(localProductsProvider).findOwn(id),
);
