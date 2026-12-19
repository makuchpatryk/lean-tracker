@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/presentation/scan_screen.dart';

import '../product_fakes.dart';
import '../product_harness.dart';

const code = '5901234123457';

class Calls {
  final picked = <Product>[];
  final createOwn = <String>[];
  var searchByName = 0;
}

Future<Calls> pumpScan(WidgetTester tester, ProductHarness harness) async {
  final calls = Calls();
  await pumpProductScreen(
    tester,
    ScanScreen(
      onPick: calls.picked.add,
      onCreateOwn: calls.createOwn.add,
      onSearchByName: () => calls.searchByName++,
    ),
    harness: harness,
  );
  return calls;
}

ProductHarness scanning({
  FakeLocalProducts? local,
  FakeProductsApi? api,
  List<String> codes = const [code],
}) => ProductHarness(
  local: local,
  api: api,
  scanner: fakeScanner(FakeCamera(), codes),
);

void main() {
  testWidgets('one product is picked at once (FR-005)', (tester) async {
    final harness = scanning(
      api: FakeProductsApi(barcodeResult: RemoteOk([offProduct()])),
    );
    final calls = await pumpScan(tester, harness);

    await tester.tap(find.text('scan $code'));
    await tester.pumpAndSettle();

    expect(calls.picked.single.name, 'Off skyr');
  });

  testWidgets(
    'several products with the barcode are listed to choose from (Q16)',
    (tester) async {
      final harness = scanning(
        api: FakeProductsApi(
          barcodeResult: RemoteOk([
            ownProduct(
              id: 'a',
              name: 'Shared 1',
              isMine: false,
              isShared: true,
            ),
            ownProduct(
              id: 'b',
              name: 'Shared 2',
              isMine: false,
              isShared: true,
            ),
          ]),
        ),
      );
      final calls = await pumpScan(tester, harness);

      await tester.tap(find.text('scan $code'));
      await tester.pumpAndSettle();

      expect(calls.picked, isEmpty);
      expect(find.text('Pick the product'), findsOneWidget);
      await tester.tap(find.text('Shared 2'));
      expect(calls.picked.single.id, 'b');
    },
  );

  testWidgets(
    'an unknown barcode offers an own product with the barcode (BR-008)',
    (tester) async {
      final calls = await pumpScan(tester, scanning());

      await tester.tap(find.text('scan $code'));
      await tester.pumpAndSettle();

      expect(find.text('No product has the barcode $code.'), findsOneWidget);
      expect(find.text('Enter without a product'), findsNothing);
      await tester.tap(find.text('Add product'));
      await tester.tap(find.text('Search by name'));
      expect(calls.createOwn, [code]);
      expect(calls.searchByName, 1);
    },
  );

  testWidgets(
    'offline and not on the device shows the OFFLINE_LOOKUP_UNAVAILABLE message (FR-005)',
    (tester) async {
      final harness = scanning(
        api: FakeProductsApi(barcodeResult: const RemoteOffline()),
      );
      final calls = await pumpScan(tester, harness);

      await tester.tap(find.text('scan $code'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'No connection, and this product is not stored on this device.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Add product'));
      expect(calls.createOwn, [code]);
    },
  );

  testWidgets('a code that is not 8 to 13 digits is ignored', (tester) async {
    final harness = scanning(codes: ['1234', 'ABCDEFGH', '12345678901234']);
    final calls = await pumpScan(tester, harness);

    for (final bad in ['1234', 'ABCDEFGH', '12345678901234']) {
      await tester.tap(find.text('scan $bad'));
    }
    await tester.pumpAndSettle();

    expect(calls.picked, isEmpty);
    expect(find.text('Pick the product'), findsNothing);
    expect(find.textContaining('No product has'), findsNothing);
  });

  testWidgets('a lookup that throws still leaves the spinner (R2)', (
    tester,
  ) async {
    final harness = scanning(api: FakeProductsApi(error: StateError('boom')));
    await pumpScan(tester, harness);

    await tester.tap(find.text('scan $code'));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Search by name'), findsOneWidget);
  });

  testWidgets(
    'a denied camera shows the message and a link to the system settings (BP-001)',
    (tester) async {
      final opened = <String>[];
      final harness = ProductHarness(
        scanner: fakeScanner(FakeCamera(denied: true), const []),
        openedSettings: opened,
      );
      final calls = await pumpScan(tester, harness);

      expect(
        find.text(
          'Camera access is off. Allow it in the system settings to scan barcodes.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Open settings'));
      await tester.tap(find.text('Search by name'));

      expect(opened, ['opened']);
      expect(calls.searchByName, 1);
    },
  );

  testWidgets('a camera that cannot start says so and offers the name search', (
    tester,
  ) async {
    final harness = ProductHarness(
      scanner: fakeScanner(FakeCamera(unavailable: true), const []),
    );
    final calls = await pumpScan(tester, harness);

    expect(find.text('The camera is not available.'), findsOneWidget);
    await tester.tap(find.text('Search by name'));
    expect(calls.searchByName, 1);
  });
}
