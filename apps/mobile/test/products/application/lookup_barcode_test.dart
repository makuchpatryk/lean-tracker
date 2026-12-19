import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/lookup_barcode.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/product.dart';

import '../../support/fakes.dart';
import '../product_fakes.dart';

const code = '5901234123457';

LookupBarcode _lookup(
  FakeLocalProducts local,
  FakeProductsApi api,
  FakeOffProductCache cache,
) => LookupBarcode(local, api, cache, FakeClock());

void main() {
  test(
    'a product stored on the device is found when the API is offline (FR-005, BR-014)',
    () async {
      final local = FakeLocalProducts(
        barcodeResult: [ownProduct(barcode: code)],
      );
      final api = FakeProductsApi(barcodeResult: const RemoteOffline());

      final result = await _lookup(local, api, FakeOffProductCache())(code);

      expect((result as BarcodeFound).candidates.single.barcode, code);
    },
  );

  test(
    'the device\'s own product keeps its values over the API\'s (R3)',
    () async {
      final local = FakeLocalProducts(
        barcodeResult: [ownProduct(id: 'mine', name: 'Edited', barcode: code)],
      );
      final api = FakeProductsApi(
        barcodeResult: RemoteOk([
          ownProduct(id: 'mine', name: 'Stale', barcode: code),
        ]),
      );

      final result = await _lookup(local, api, FakeOffProductCache())(code);

      expect((result as BarcodeFound).candidates.single.name, 'Edited');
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

    final result = await _lookup(
      FakeLocalProducts(),
      api,
      FakeOffProductCache(),
    )(code);

    expect((result as BarcodeFound).candidates.map((p) => p.name), [
      'Shared 1',
      'Shared 2',
      'Off skyr',
    ]);
  });

  test('the API Open Food Facts product is cached (AD13)', () async {
    final cache = FakeOffProductCache();
    final api = FakeProductsApi(barcodeResult: RemoteOk([offProduct()]));

    await _lookup(FakeLocalProducts(), api, cache)(code);

    expect(cache.saved.map((p) => p.barcode), [code]);
  });

  test(
    'the fresh API values replace a local Open Food Facts product',
    () async {
      final local = FakeLocalProducts(
        barcodeResult: [offProduct(name: 'Old name')],
      );
      final api = FakeProductsApi(
        barcodeResult: RemoteOk([offProduct(name: 'New name')]),
      );

      final result = await _lookup(local, api, FakeOffProductCache())(code);

      expect((result as BarcodeFound).candidates.map((p) => p.name), [
        'New name',
      ]);
    },
  );

  test('a barcode nobody has opens the own-product form (BR-008)', () async {
    final result = await _lookup(
      FakeLocalProducts(),
      FakeProductsApi(),
      FakeOffProductCache(),
    )(code);

    expect((result as BarcodeNotFound).barcode, code);
  });

  test(
    'offline and not local or cached gives OFFLINE_LOOKUP_UNAVAILABLE (FR-005)',
    () async {
      final api = FakeProductsApi(barcodeResult: const RemoteOffline());

      final result = await _lookup(
        FakeLocalProducts(),
        api,
        FakeOffProductCache(),
      )(code);

      expect((result as OfflineLookupUnavailable).barcode, code);
    },
  );

  test('an API failure is also "unavailable", never "not found"', () async {
    final api = FakeProductsApi(barcodeResult: const RemoteFailed());

    final result = await _lookup(
      FakeLocalProducts(),
      api,
      FakeOffProductCache(),
    )(code);

    expect(result, isA<OfflineLookupUnavailable>());
  });

  test('offline, the cached product of the barcode is found (AD13)', () async {
    final cache = FakeOffProductCache(cached: [offProduct()]);
    final api = FakeProductsApi(barcodeResult: const RemoteOffline());

    final result = await _lookup(FakeLocalProducts(), api, cache)(code);

    expect((result as BarcodeFound).candidates.single.barcode, code);
    expect(cache.saved, isEmpty);
  });

  test(
    'Open Food Facts did not answer: own candidates plus the cache, no "not found"',
    () async {
      final local = FakeLocalProducts(
        barcodeResult: [ownProduct(barcode: code)],
      );
      final api = FakeProductsApi(
        barcodeResult: const RemoteOk([]),
        offUnavailable: true,
      );
      final cache = FakeOffProductCache(cached: [offProduct()]);

      final result = await _lookup(local, api, cache)(code);

      expect((result as BarcodeFound).candidates.map((p) => p.source), [
        ProductSource.own,
        ProductSource.off,
      ]);
    },
  );

  test(
    'Open Food Facts did not answer and nothing is known: unavailable, not not-found',
    () async {
      final api = FakeProductsApi(
        barcodeResult: const RemoteOk([]),
        offUnavailable: true,
      );

      final result = await _lookup(
        FakeLocalProducts(),
        api,
        FakeOffProductCache(),
      )(code);

      expect(result, isA<OfflineLookupUnavailable>());
    },
  );
}
