import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/application/search_products.dart';

import '../../support/fakes.dart';
import '../product_fakes.dart';

SearchProducts _search(
  FakeLocalProducts local,
  FakeProductsApi api,
  FakeOffProductCache cache,
) => SearchProducts(local, api, cache, FakeClock());

void main() {
  test('a query shorter than 2 characters searches nothing (FR-006)', () async {
    final local = FakeLocalProducts();
    final api = FakeProductsApi();
    final cache = FakeOffProductCache();

    final result = await _search(local, api, cache)(' a ').last;

    expect(result, isA<SearchTooShort>());
    expect(local.queries, isEmpty);
    expect(api.queries, isEmpty);
    expect(cache.queries, isEmpty);
  });

  test('the device answers first, the complete result follows (R5)', () async {
    final local = FakeLocalProducts(
      searchResult: [ownProduct(name: 'Skyr mine')],
    );
    final api = FakeProductsApi(
      searchResult: RemoteOk([offProduct(name: 'Skyr off')]),
    );
    final cache = FakeOffProductCache(
      cached: [offProduct(name: 'Skyr cached', barcode: '11111111')],
    );

    final emitted = await _search(local, api, cache)('sky').toList();

    expect(emitted, hasLength(2));
    final first = emitted.first as SearchResults;
    expect(first.onlinePending, isTrue);
    expect(first.products.map((p) => p.name), ['Skyr mine', 'Skyr cached']);
    final last = emitted.last as SearchResults;
    expect(last.onlinePending, isFalse);
    expect(last.products.map((p) => p.name), ['Skyr mine', 'Skyr off']);
  });

  test(
    'local products come first, then API products that are not local yet',
    () async {
      final mine = ownProduct(id: 'mine', name: 'Skyr mine');
      final local = FakeLocalProducts(searchResult: [mine]);
      final api = FakeProductsApi(
        searchResult: RemoteOk([
          mine, // the API returns the user's own product too
          ownProduct(id: 'shared', name: 'Skyr shared', isMine: false),
          offProduct(name: 'Skyr off'),
        ]),
      );

      final result =
          await _search(local, api, FakeOffProductCache())('sky').last
              as SearchResults;

      expect(result.products.map((p) => p.name), [
        'Skyr mine',
        'Skyr shared',
        'Skyr off',
      ]);
      expect(result.onlineResultsMissing, isFalse);
      expect(result.offResultsMissing, isFalse);
    },
  );

  test('every Open Food Facts product the API returns is cached', () async {
    final cache = FakeOffProductCache();
    final api = FakeProductsApi(
      searchResult: RemoteOk([
        ownProduct(id: 'shared', name: 'Skyr shared', isMine: false),
        offProduct(name: 'Skyr off', barcode: '11111111'),
      ]),
    );

    await _search(FakeLocalProducts(), api, cache)('sky').last;

    expect(cache.saved.map((p) => p.barcode), ['11111111']);
  });

  test(
    'a local Open Food Facts product takes the fresh values of the API',
    () async {
      final stale = offProduct(name: 'Skyr old', barcode: '11111111');
      final local = FakeLocalProducts(searchResult: [stale]);
      final api = FakeProductsApi(
        searchResult: RemoteOk([
          offProduct(name: 'Skyr new', barcode: '11111111'),
        ]),
      );

      final result =
          await _search(local, api, FakeOffProductCache())('sky').last
              as SearchResults;

      expect(result.products.map((p) => p.name), ['Skyr new']);
    },
  );

  test(
    'the device\'s own product is not replaced by the API\'s version (R3)',
    () async {
      final local = FakeLocalProducts(
        searchResult: [ownProduct(id: 'mine', name: 'Skyr edited')],
      );
      final api = FakeProductsApi(
        searchResult: RemoteOk([ownProduct(id: 'mine', name: 'Skyr stale')]),
      );

      final result =
          await _search(local, api, FakeOffProductCache())('sky').last
              as SearchResults;

      expect(result.products.map((p) => p.name), ['Skyr edited']);
    },
  );

  test(
    'a result has at most 30 products, in the order of FR-006 (R4)',
    () async {
      final local = FakeLocalProducts(
        searchResult: [
          for (var i = 0; i < 25; i++) ownProduct(id: 'l$i', name: 'Local $i'),
        ],
      );
      final api = FakeProductsApi(
        searchResult: RemoteOk([
          for (var i = 0; i < 30; i++)
            offProduct(name: 'Off $i', barcode: '${10000000 + i}'),
        ]),
      );

      final result =
          await _search(local, api, FakeOffProductCache())('of').last
              as SearchResults;

      expect(result.products, hasLength(30));
      expect(result.products.first.name, 'Local 0');
      expect(result.products[25].name, 'Off 0');
    },
  );

  test(
    'when Open Food Facts did not answer the cache adds its products',
    () async {
      final api = FakeProductsApi(
        searchResult: RemoteOk([
          ownProduct(id: 'shared', name: 'Skyr shared', isMine: false),
        ]),
        offUnavailable: true,
      );
      final cache = FakeOffProductCache(
        cached: [offProduct(name: 'Skyr cached', barcode: '11111111')],
      );

      final result =
          await _search(FakeLocalProducts(), api, cache)('skyr').last
              as SearchResults;

      expect(result.products.map((p) => p.name), [
        'Skyr shared',
        'Skyr cached',
      ]);
      expect(result.onlineResultsMissing, isFalse);
      expect(result.offResultsMissing, isTrue);
    },
  );

  test(
    'a cached product the API already returned is not listed twice',
    () async {
      final api = FakeProductsApi(
        searchResult: RemoteOk([
          offProduct(name: 'Skyr fresh', barcode: '11111111'),
        ]),
        offUnavailable: true,
      );
      final cache = FakeOffProductCache(
        cached: [offProduct(name: 'Skyr cached', barcode: '11111111')],
      );

      final result =
          await _search(FakeLocalProducts(), api, cache)('skyr').last
              as SearchResults;

      expect(result.products.map((p) => p.name), ['Skyr fresh']);
    },
  );

  test(
    'offline returns the local products and the cache, and says so (BR-014)',
    () async {
      final local = FakeLocalProducts(searchResult: [ownProduct()]);
      final api = FakeProductsApi(searchResult: const RemoteOffline());
      final cache = FakeOffProductCache(
        cached: [offProduct(name: 'Skyr cached', barcode: '11111111')],
      );

      final result =
          await _search(local, api, cache)('sky').last as SearchResults;

      expect(result.products.map((p) => p.name), ['Skyr', 'Skyr cached']);
      expect(result.onlineResultsMissing, isTrue);
      expect(result.offResultsMissing, isFalse);
      expect(cache.saved, isEmpty);
    },
  );

  test(
    'offline, a local Open Food Facts product shows the cached values',
    () async {
      final local = FakeLocalProducts(
        searchResult: [offProduct(name: 'Skyr old', barcode: '11111111')],
      );
      final cache = FakeOffProductCache(
        cached: [offProduct(name: 'Skyr new', barcode: '11111111')],
      );

      final result =
          await _search(
                local,
                FakeProductsApi(searchResult: const RemoteOffline()),
                cache,
              )('sky').last
              as SearchResults;

      expect(result.products.map((p) => p.name), ['Skyr new']);
    },
  );

  test('an API failure is treated like offline', () async {
    final api = FakeProductsApi(searchResult: const RemoteFailed());

    final result =
        await _search(FakeLocalProducts(), api, FakeOffProductCache())(
              'sky',
            ).last
            as SearchResults;

    expect(result.products, isEmpty);
    expect(result.onlineResultsMissing, isTrue);
  });

  test(
    'the query is trimmed and cut to 30 characters before it is sent',
    () async {
      final local = FakeLocalProducts();
      final api = FakeProductsApi(offUnavailable: true);
      final cache = FakeOffProductCache();

      await _search(local, api, cache)('  ${'a' * 40}  ').last;

      expect(local.queries.single, 'a' * 30);
      expect(api.queries.single, 'a' * 30);
      expect(cache.queries.single, 'a' * 30);
    },
  );
}
