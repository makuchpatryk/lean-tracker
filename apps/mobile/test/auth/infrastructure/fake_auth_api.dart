import 'dart:convert';

import 'package:dio/dio.dart';

/// One request the fake API got.
typedef SentRequest = ({
  String path,
  Map<String, Object?> body,
  String? authorization,
});

/// The auth routes of the API: answers each path with what [on] set for it.
class FakeAuthApi implements HttpClientAdapter {
  final requests = <SentRequest>[];
  final _answers = <String, Future<ResponseBody> Function()>{};

  Dio dio() =>
      Dio(BaseOptions(baseUrl: 'http://api.test'))..httpClientAdapter = this;

  /// Answers [path] with [status] and the JSON [body], after [gate] when it is given.
  void on(String path, int status, {Object? body, Future<void>? gate}) {
    _answers[path] = () async {
      await gate;
      return ResponseBody.fromString(
        body == null ? '' : jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    };
  }

  /// Answers [path] with a contract error.
  void fail(String path, int status, String code) =>
      on(path, status, body: {'code': code, 'message': 'x'});

  /// Lets every call to [path] fail like a phone without a network.
  void offline(String path) =>
      _answers[path] = () async => throw DioException.connectionError(
        requestOptions: RequestOptions(path: path),
        reason: 'offline',
      );

  List<SentRequest> to(String path) => [
    for (final r in requests)
      if (r.path == path) r,
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = [
      if (requestStream != null)
        for (final chunk in await requestStream.toList()) ...chunk,
    ];
    requests.add((
      path: options.path,
      body: bytes.isEmpty
          ? const {}
          : jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
      authorization: options.headers['Authorization'] as String?,
    ));
    final answer = _answers[options.path];
    if (answer == null) throw StateError('No answer set for ${options.path}');
    return answer();
  }

  @override
  void close({bool force = false}) {}
}

/// The contract's session as JSON.
Map<String, Object?> sessionJson({
  String accessToken = 'access-1',
  String refreshToken = 'refresh-1',
  required DateTime expiresAt,
  String userId = 'user-1',
  String? email = 'user@example.com',
  String reauthMethod = 'password',
}) => {
  'access_token': accessToken,
  'refresh_token': refreshToken,
  'expires_at': expiresAt.toUtc().toIso8601String(),
  'user_id': userId,
  'email': email,
  'reauth_method': reauthMethod,
};
