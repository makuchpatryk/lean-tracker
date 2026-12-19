import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/gen/models/base_unit.dart' as api;
import 'package:lean_tracker/gen/models/product.dart' as api;
import 'package:lean_tracker/gen/models/product_list.dart';
import 'package:lean_tracker/gen/models/product_source.dart' as api;
import 'package:lean_tracker/gen/products/products_client.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/infrastructure/api_products.dart';

api.Product wire({
  api.ProductSource source = api.ProductSource.off,
  api.BaseUnit unit = api.BaseUnit.ml,
}) => api.Product(
  id: 'id-1',
  source: source,
  name: 'Milk',
  baseUnit: unit,
  kcalPer100: 42,
  proteinPer100: 3.4,
  fatPer100: 1.5,
  carbsPer100: 5,
  isShared: false,
  isMine: false,
  updatedAt: DateTime.utc(2026, 12, 1),
);

DioException dioError(DioExceptionType type, {int? status}) => DioException(
  requestOptions: RequestOptions(path: '/x'),
  type: type,
  response: status == null
      ? null
      : Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: status,
        ),
);

/// A [ProductsClient] that returns [list] or throws [error].
class FakeClient implements ProductsClient {
  FakeClient({
    this.list = const ProductList(items: [], offUnavailable: false),
    this.error,
  });

  ProductList list;
  Object? error;

  @override
  Future<ProductList> searchProducts({required String q}) async {
    if (error != null) throw error!;
    return list;
  }

  @override
  Future<ProductList> getProductsByBarcode({required String code}) async {
    if (error != null) throw error!;
    return list;
  }
}

void main() {
  test('maps the wire product, including ml and the author flag', () async {
    final client = FakeClient(
      list: ProductList(items: [wire()], offUnavailable: false),
    );

    final result = await ApiProducts(client).search('milk');

    final product = (result as RemoteOk<RemoteProducts>).value.items.single;
    expect(product.source, ProductSource.off);
    expect(product.unit, ProductUnit.ml);
    expect(product.kcalPer100, 42);
    expect(product.isMine, isFalse);
  });

  test('a product of an unknown source or unit is left out', () async {
    final client = FakeClient(
      list: ProductList(
        items: [
          wire(source: api.ProductSource.$unknown),
          wire(unit: api.BaseUnit.$unknown),
          wire(),
        ],
        offUnavailable: false,
      ),
    );

    final result = await ApiProducts(client).byBarcode('12345678');

    expect((result as RemoteOk<RemoteProducts>).value.items, hasLength(1));
  });

  test(
    'timeouts and connection errors are offline, a server answer is a failure',
    () async {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
      ]) {
        final api = ApiProducts(FakeClient(error: dioError(type)));
        expect(
          await api.search('milk'),
          isA<RemoteOffline<RemoteProducts>>(),
          reason: '$type',
        );
      }
      final failing = ApiProducts(
        FakeClient(error: dioError(DioExceptionType.badResponse, status: 500)),
      );
      expect(await failing.search('milk'), isA<RemoteFailed<RemoteProducts>>());
    },
  );

  test(
    'an answer that is not the contract is a failure, not an exception',
    () async {
      for (final error in <Object>[
        const FormatException('bad body'),
        TypeError(),
      ]) {
        final api = ApiProducts(FakeClient(error: error));
        expect(await api.search('milk'), isA<RemoteFailed<RemoteProducts>>());
        expect(
          await api.byBarcode('12345678'),
          isA<RemoteFailed<RemoteProducts>>(),
        );
      }
    },
  );

  test('the off_unavailable flag of the answer is kept', () async {
    final client = FakeClient(
      list: ProductList(
        items: [wire(source: api.ProductSource.own)],
        offUnavailable: true,
      ),
    );

    final result = await ApiProducts(client).byBarcode('12345678');

    final remote = (result as RemoteOk<RemoteProducts>).value;
    expect(remote.offUnavailable, isTrue);
    expect(remote.items.single.source, ProductSource.own);
  });
}
