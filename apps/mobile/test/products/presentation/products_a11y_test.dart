@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';
import 'package:lean_tracker/products/presentation/add_product_screen.dart';
import 'package:lean_tracker/products/presentation/product_form_screen.dart';
import 'package:lean_tracker/products/presentation/scan_screen.dart';

import '../../support/a11y_harness.dart';
import '../product_fakes.dart';
import '../product_harness.dart';

/// Recents, favorites and a search result, so the list rows and their stars are checked, not only the empty state.
ProductHarness _filled() => ProductHarness(
  local: FakeLocalProducts(searchResult: [ownProduct(name: 'Skyr mine')]),
  api: FakeProductsApi(searchResult: RemoteOk([offProduct(name: 'Skyr off')])),
  favorites: FakeFavoritesStore(favorites: [ownProduct(name: 'Skyr favorite')]),
  recents: FakeRecentsStore(
    recents: [
      RecentProduct(
        product: ownProduct(name: 'Skyr recent'),
        quantity: 2,
        unit: RecentUnit.serving,
        usedAt: DateTime.utc(2026, 12, 9),
      ),
    ],
  ),
);

AddProductScreen _add() => AddProductScreen(
  title: 'Add to: Lunch',
  onPick: (_) {},
  onPickRecent: (_) {},
  onScan: () {},
  onCreateOwn: () {},
  onEnterWithout: () {},
  onEdit: (_) {},
);

void main() {
  a11yScreenTests('Add entry (recents and favorites)', (tester, v) async {
    await pumpProductScreen(
      tester,
      _add(),
      harness: _filled(),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Add entry (search results)', (tester, v) async {
    await pumpProductScreen(
      tester,
      _add(),
      harness: _filled(),
      locale: v.locale,
      textScale: v.textScale,
    );
    await tester.enterText(find.byType(TextField), 'sk');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  });

  a11yScreenTests('Scanner', (tester, v) async {
    await pumpProductScreen(
      tester,
      ScanScreen(
        onPick: (_) {},
        onCreateOwn: (_) {},
        onEnterWithout: () {},
        onSearchByName: () {},
      ),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Scanner (camera denied)', (tester, v) async {
    await pumpProductScreen(
      tester,
      ScanScreen(
        onPick: (_) {},
        onCreateOwn: (_) {},
        onEnterWithout: () {},
        onSearchByName: () {},
      ),
      harness: ProductHarness(
        scanner: fakeScanner(FakeCamera(denied: true), const []),
      ),
      locale: v.locale,
      textScale: v.textScale,
    );
  });

  a11yScreenTests('Own product', (tester, v) async {
    await pumpProductScreen(
      tester,
      ProductFormScreen.create(onSaved: (_) {}),
      locale: v.locale,
      textScale: v.textScale,
    );
  });
}
