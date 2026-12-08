import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/lookup_barcode.dart';
import 'package:lean_tracker/products/application/product_ports.dart';

import '../product_fakes.dart';

const code = '5901234123457';

void main() {
  test(
    'a product stored on the device is found without the API (FR-005, BR-014)',
    () async {
      final local = FakeLocalProducts(
        barcodeResult: [ownProduct(barcode: code)],
      );
      final api = FakeProductsApi(barcodeResult: const RemoteOffline());

      final result = await LookupBarcode(local, api)(code);

      expect((result as BarcodeFound).candidates.single.barcode, code);
    },
  );

  test('otherwise the API candidates are returned in the API order', () async {
    final api = FakeProductsApi(
      barcodeResult: RemoteOk([
        ownProduct(id: 'a', name: 'Shared 1', isMine: false),
        ownProduct(id: 'b', name: 'Shared 2', isMine: false),
        offProduct(),
      ]),
    );

    final result = await LookupBarcode(FakeLocalProducts(), api)(code);

    expect((result as BarcodeFound).candidates.map((p) => p.name), [
      'Shared 1',
      'Shared 2',
      'Off skyr',
    ]);
  });

  test('a barcode nobody has opens the own-product form (BR-008)', () async {
    final result = await LookupBarcode(FakeLocalProducts(), FakeProductsApi())(
      code,
    );

    expect((result as BarcodeNotFound).barcode, code);
  });

  test(
    'offline and not local gives OFFLINE_LOOKUP_UNAVAILABLE (FR-005)',
    () async {
      final api = FakeProductsApi(barcodeResult: const RemoteOffline());

      final result = await LookupBarcode(FakeLocalProducts(), api)(code);

      expect((result as OfflineLookupUnavailable).barcode, code);
    },
  );

  test('an API failure is also "unavailable", never "not found"', () async {
    final api = FakeProductsApi(barcodeResult: const RemoteFailed());

    final result = await LookupBarcode(FakeLocalProducts(), api)(code);

    expect(result, isA<OfflineLookupUnavailable>());
  });
}
