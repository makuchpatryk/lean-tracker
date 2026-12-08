import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/application/search_products.dart';

import '../product_fakes.dart';

void main() {
  test('a query shorter than 2 characters searches nothing (FR-006)', () async {
    final local = FakeLocalProducts();
    final api = FakeProductsApi();

    final result = await SearchProducts(local, api)(' a ');

    expect(result, isA<SearchTooShort>());
    expect(local.queries, isEmpty);
    expect(api.queries, isEmpty);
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

      final result = await SearchProducts(local, api)('sky') as SearchResults;

      expect(result.products.map((p) => p.name), [
        'Skyr mine',
        'Skyr shared',
        'Skyr off',
      ]);
      expect(result.onlineResultsMissing, isFalse);
    },
  );

  test('offline returns only local products and says so (BR-014)', () async {
    final local = FakeLocalProducts(searchResult: [ownProduct()]);
    final api = FakeProductsApi(searchResult: const RemoteOffline());

    final result = await SearchProducts(local, api)('sky') as SearchResults;

    expect(result.products, hasLength(1));
    expect(result.onlineResultsMissing, isTrue);
  });

  test('an API failure is treated like missing online results', () async {
    final api = FakeProductsApi(searchResult: const RemoteFailed());

    final result =
        await SearchProducts(FakeLocalProducts(), api)('sky') as SearchResults;

    expect(result.products, isEmpty);
    expect(result.onlineResultsMissing, isTrue);
  });

  test(
    'the query is trimmed and cut to 30 characters before it is sent',
    () async {
      final local = FakeLocalProducts();
      final api = FakeProductsApi();

      await SearchProducts(local, api)('  ${'a' * 40}  ');

      expect(local.queries.single, 'a' * 30);
      expect(api.queries.single, 'a' * 30);
    },
  );
}
