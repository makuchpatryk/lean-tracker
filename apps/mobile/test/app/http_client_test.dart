import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/http_client.dart';
import 'package:lean_tracker/network/missing_token.dart';

import '../support/fakes.dart';

/// Answers every request with [status] and a JSON [body], and counts the requests.
class _FixedAdapter implements HttpClientAdapter {
  _FixedAdapter(this.status, this.body);

  final int status;
  final Map<String, Object?> body;
  int requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Calls GET [path] on a Dio from [createApiDio] whose server answers [status] with [code], and returns
/// how often the account-deleted reaction ran and how many requests were sent.
Future<(int reactions, int requests)> request(
  String path,
  int status,
  String code,
) async {
  var reactions = 0;
  final adapter = _FixedAdapter(status, {'code': code, 'message': 'x'});
  final dio = createApiDio(
    FakeAuthGateway(),
    baseUrl: 'http://api.test',
    onAccountDeleted: () => reactions++,
  )..httpClientAdapter = adapter;
  try {
    await dio.get<Object?>(path);
  } on DioException {
    // The caller still gets the error; only the reaction is checked here.
  }
  return (reactions, adapter.requests);
}

void main() {
  test(
    '401 ACCOUNT_DELETED from any route runs the reaction once, no retry (FR-016)',
    () async {
      for (final path in ['/v1/products/search?q=oats', '/v1/sync/pull']) {
        final (reactions, requests) = await request(
          path,
          401,
          'ACCOUNT_DELETED',
        );

        expect(reactions, 1, reason: path);
        expect(requests, 1, reason: path);
      }
    },
  );

  test('a plain 401 or another error does not run the reaction', () async {
    expect((await request('/v1/sync/pull', 401, 'UNAUTHORIZED')).$1, 0);
    expect((await request('/v1/sync/pull', 500, 'ACCOUNT_DELETED')).$1, 0);
  });

  test(
    'a request without a token is marked, one with a token is not',
    () async {
      for (final (token, marked) in [(null, true), ('access', false)]) {
        final dio = createApiDio(
          FakeAuthGateway()..token = token,
          baseUrl: 'http://api.test',
          onAccountDeleted: () {},
        )..httpClientAdapter = _FixedAdapter(401, {'code': 'UNAUTHORIZED'});

        await expectLater(
          dio.get<Object?>('/v1/sync/pull'),
          throwsA(
            isA<DioException>()
                .having(wasWithoutToken, 'marked', marked)
                .having(
                  (e) => e.requestOptions.headers['Authorization'],
                  'header',
                  token == null ? isNull : 'Bearer access',
                ),
          ),
        );
      }
    },
  );

  test('the error still reaches the caller', () async {
    final dio = createApiDio(
      FakeAuthGateway(),
      baseUrl: 'http://api.test',
      onAccountDeleted: () {},
    )..httpClientAdapter = _FixedAdapter(401, {'code': 'ACCOUNT_DELETED'});

    await expectLater(
      dio.get<Object?>('/v1/sync/pull'),
      throwsA(isA<DioException>()),
    );
  });
}
