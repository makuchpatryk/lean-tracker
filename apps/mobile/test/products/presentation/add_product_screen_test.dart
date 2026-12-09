@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';
import 'package:lean_tracker/products/presentation/add_product_screen.dart';

import '../product_fakes.dart';
import '../product_harness.dart';

class Calls {
  final picked = <Product>[];
  final pickedRecent = <RecentProduct>[];
  final edited = <Product>[];
  var scan = 0;
  var createOwn = 0;
  var enterWithout = 0;
}

Future<Calls> pumpAdd(WidgetTester tester, ProductHarness harness) async {
  final calls = Calls();
  await pumpProductScreen(
    tester,
    AddProductScreen(
      title: 'Add to: Lunch',
      onPick: calls.picked.add,
      onPickRecent: calls.pickedRecent.add,
      onScan: () => calls.scan++,
      onCreateOwn: () => calls.createOwn++,
      onEnterWithout: () => calls.enterWithout++,
      onEdit: calls.edited.add,
    ),
    harness: harness,
  );
  return calls;
}

/// Types [text] and waits out the search pause, so the debounced search has run (FR-006).
Future<void> typeQuery(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'shows local and API products for a query of 2 characters (FR-006)',
    (tester) async {
      final harness = ProductHarness(
        local: FakeLocalProducts(searchResult: [ownProduct(name: 'Skyr mine')]),
        api: FakeProductsApi(
          searchResult: RemoteOk([offProduct(name: 'Skyr off')]),
        ),
      );
      await pumpAdd(tester, harness);

      await typeQuery(tester, 'sk');

      expect(find.text('Skyr mine'), findsOneWidget);
      expect(find.text('Skyr off'), findsOneWidget);
      expect(harness.local.queries, ['sk']);
    },
  );

  testWidgets('typing sends one search, after a pause of 300 ms', (
    tester,
  ) async {
    final harness = ProductHarness();
    await pumpAdd(tester, harness);

    for (final text in ['sk', 'sky', 'skyr']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 199));
    expect(harness.local.queries, isEmpty);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();

    expect(harness.local.queries, ['skyr']);
    expect(harness.api.queries, ['skyr']);
  });

  testWidgets('the keyboard search key searches without waiting', (
    tester,
  ) async {
    final harness = ProductHarness();
    await pumpAdd(tester, harness);

    await tester.enterText(find.byType(TextField), 'skyr');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(harness.local.queries, ['skyr']);

    // The pause that was running is cancelled: no second search follows.
    await tester.pump(const Duration(milliseconds: 300));
    expect(harness.local.queries, ['skyr']);
  });

  testWidgets('leaving the screen cancels a search that is waiting', (
    tester,
  ) async {
    final harness = ProductHarness();
    await pumpAdd(tester, harness);
    await tester.enterText(find.byType(TextField), 'skyr');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));

    expect(harness.local.queries, isEmpty);
  });

  testWidgets('one character searches nothing and offers the two ways out', (
    tester,
  ) async {
    final harness = ProductHarness();
    await pumpAdd(tester, harness);

    await typeQuery(tester, 's');

    expect(harness.local.queries, isEmpty);
    expect(find.text('Add own product'), findsOneWidget);
    expect(find.text('Enter without a product'), findsOneWidget);
  });

  testWidgets(
    'no results offers an own product and entering without one (BR-008)',
    (tester) async {
      final harness = ProductHarness();
      final calls = await pumpAdd(tester, harness);

      await typeQuery(tester, 'nothing');
      expect(find.text('No products found'), findsOneWidget);

      await tester.tap(find.text('Add own product'));
      await tester.tap(find.text('Enter without a product'));

      expect(calls.createOwn, 1);
      expect(calls.enterWithout, 1);
    },
  );

  testWidgets('tapping a product picks it', (tester) async {
    final harness = ProductHarness(
      local: FakeLocalProducts(searchResult: [offProduct(name: 'Skyr off')]),
    );
    final calls = await pumpAdd(tester, harness);

    await typeQuery(tester, 'sk');
    await tester.tap(find.text('Skyr off'));

    expect(calls.picked.single.name, 'Skyr off');
  });

  testWidgets('offline says only device products are shown (BR-014)', (
    tester,
  ) async {
    final harness = ProductHarness(
      local: FakeLocalProducts(searchResult: [ownProduct(name: 'Skyr mine')]),
      api: FakeProductsApi(searchResult: const RemoteOffline()),
    );
    await pumpAdd(tester, harness);

    await typeQuery(tester, 'sk');

    expect(find.text('Skyr mine'), findsOneWidget);
    expect(
      find.text('No connection: showing only products stored on this device.'),
      findsOneWidget,
    );
  });

  testWidgets('only the user\'s own products get an edit button', (
    tester,
  ) async {
    final harness = ProductHarness(
      local: FakeLocalProducts(
        searchResult: [
          ownProduct(id: 'a', name: 'Skyr mine'),
          ownProduct(
            id: 'b',
            name: 'Skyr shared',
            isMine: false,
            isShared: true,
          ),
          offProduct(name: 'Skyr off'),
        ],
      ),
    );
    final calls = await pumpAdd(tester, harness);

    await typeQuery(tester, 'sk');
    expect(find.byTooltip('Edit product'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit product'));

    expect(calls.edited.single.id, 'a');
    expect(find.textContaining('Your product'), findsOneWidget);
    expect(find.textContaining('Shared'), findsOneWidget);
  });

  testWidgets('the scan button opens the scanner', (tester) async {
    final calls = await pumpAdd(tester, ProductHarness());

    await tester.tap(find.text('Scan barcode'));

    expect(calls.scan, 1);
  });

  group('favorites and recents tabs (FR-009, BP-003)', () {
    testWidgets('the tabs are Search, Favorites and Recents', (tester) async {
      await pumpAdd(tester, ProductHarness());

      expect(find.widgetWithText(Tab, 'Search'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Favorites'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Recents'), findsOneWidget);
    });

    testWidgets('empty lists say so', (tester) async {
      await pumpAdd(tester, ProductHarness());

      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('No favorites yet'), findsOneWidget);

      await tester.tap(find.text('Recents'));
      await tester.pumpAndSettle();
      expect(find.text('No recent products'), findsOneWidget);
    });

    testWidgets('a favorite is listed and picking it returns the product', (
      tester,
    ) async {
      final harness = ProductHarness(
        favorites: FakeFavoritesStore(
          favorites: [ownProduct(name: 'Skyr fav')],
        ),
      );
      final calls = await pumpAdd(tester, harness);

      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skyr fav'));

      expect(calls.picked.single.key, 'own:p1');
    });

    testWidgets('picking a recent returns it with its last quantity and unit', (
      tester,
    ) async {
      final harness = ProductHarness(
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
      final calls = await pumpAdd(tester, harness);

      await tester.tap(find.text('Recents'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skyr recent'));

      final recent = calls.pickedRecent.single;
      expect(recent.product.key, 'own:p1');
      expect(recent.quantity, 2);
      expect(recent.unit, RecentUnit.serving);
      expect(calls.picked, isEmpty);
    });

    testWidgets('tapping the star marks a search result without picking it', (
      tester,
    ) async {
      final harness = ProductHarness(
        local: FakeLocalProducts(searchResult: [ownProduct(name: 'Skyr mine')]),
      );
      final calls = await pumpAdd(tester, harness);
      await typeQuery(tester, 'sk');

      await tester.tap(find.byTooltip('Add to favorites'));
      await tester.pumpAndSettle();

      expect(harness.favorites.favorites.single.key, 'own:p1');
      expect(calls.picked, isEmpty);
      expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    });

    testWidgets('tapping a filled star removes the favorite', (tester) async {
      final harness = ProductHarness(
        local: FakeLocalProducts(searchResult: [ownProduct(name: 'Skyr mine')]),
        favorites: FakeFavoritesStore(
          favorites: [ownProduct(name: 'Skyr mine')],
        ),
      );
      await pumpAdd(tester, harness);
      await typeQuery(tester, 'sk');

      await tester.tap(find.byTooltip('Remove from favorites'));
      await tester.pumpAndSettle();

      expect(harness.favorites.favorites, isEmpty);
      expect(find.byTooltip('Add to favorites'), findsOneWidget);
    });

    testWidgets('a star that cannot be saved says so', (tester) async {
      final harness = ProductHarness(
        local: FakeLocalProducts(searchResult: [ownProduct(name: 'Skyr mine')]),
        favorites: FakeFavoritesStore(failToggle: true),
      );
      await pumpAdd(tester, harness);
      await typeQuery(tester, 'sk');

      await tester.tap(find.byTooltip('Add to favorites'));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't update favorites."), findsOneWidget);
    });
  });
}
