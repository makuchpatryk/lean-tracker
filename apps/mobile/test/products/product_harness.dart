import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/products/presentation/product_providers.dart';
import 'package:lean_tracker/ui/theme.dart';

import '../support/fakes.dart';
import 'product_fakes.dart';

/// What a [fakeScanner] shows: buttons that play the camera reading a code, or a denied camera.
class FakeCamera {
  FakeCamera({this.denied = false, this.unavailable = false});

  final bool denied;
  final bool unavailable;
}

/// A scanner builder for tests: no camera, a button per code the test wants to "scan".
ScannerViewBuilder fakeScanner(FakeCamera camera, List<String> codes) =>
    (
      context, {
      required onCode,
      required permissionDenied,
      required unavailable,
    }) {
      if (camera.denied) return permissionDenied(context);
      if (camera.unavailable) return unavailable(context);
      return Column(
        children: [
          for (final code in codes)
            TextButton(
              onPressed: () => onCode(code),
              child: Text('scan $code'),
            ),
        ],
      );
    };

class ProductHarness {
  ProductHarness({
    FakeLocalProducts? local,
    FakeProductsApi? api,
    FakeOffProductCache? cache,
    FakeFavoritesStore? favorites,
    FakeRecentsStore? recents,
    this.scanner,
    this.openedSettings,
  }) : local = local ?? FakeLocalProducts(),
       api = api ?? FakeProductsApi(),
       cache = cache ?? FakeOffProductCache(),
       favorites = favorites ?? FakeFavoritesStore(),
       recents = recents ?? FakeRecentsStore();

  final FakeLocalProducts local;
  final FakeProductsApi api;
  final FakeOffProductCache cache;
  final FakeFavoritesStore favorites;
  final FakeRecentsStore recents;
  final ScannerViewBuilder? scanner;
  final List<String>? openedSettings;
}

/// Pumps [screen] pushed on top of a base page, with the products providers backed by fakes. The view is
/// 360 dp wide and tall enough that a ListView builds every child.
Future<ProductHarness> pumpProductScreen(
  WidgetTester tester,
  Widget screen, {
  ProductHarness? harness,
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  final h = harness ?? ProductHarness();
  tester.view
    ..physicalSize = const Size(1080, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localProductsProvider.overrideWithValue(h.local),
        productsApiProvider.overrideWithValue(h.api),
        offProductCacheProvider.overrideWithValue(h.cache),
        favoritesStoreProvider.overrideWithValue(h.favorites),
        recentsStoreProvider.overrideWithValue(h.recents),
        productsClockProvider.overrideWithValue(FakeClock()),
        productsUuidProvider.overrideWithValue(FakeUuid()),
        scannerViewBuilderProvider.overrideWithValue(
          h.scanner ?? fakeScanner(FakeCamera(), const []),
        ),
        openSystemSettingsProvider.overrideWithValue(() async {
          h.openedSettings?.add('opened');
        }),
      ],
      child: MaterialApp(
        locale: locale,
        theme: lightTheme(),
        darkTheme: darkTheme(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('pl')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(body: Text('base page')),
      ),
    ),
  );
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(MaterialPageRoute<void>(builder: (_) => screen));
  await tester.pumpAndSettle();
  return h;
}
