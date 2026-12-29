import 'package:dio/dio.dart';

const _withoutToken = 'without_token';

/// Marks a request that goes out without an access token, because the session could not be refreshed now.
void markWithoutToken(RequestOptions options) =>
    options.extra[_withoutToken] = true;

/// Whether the failed request was marked by [markWithoutToken]. Its 401 says nothing about the session.
bool wasWithoutToken(DioException e) =>
    e.requestOptions.extra[_withoutToken] == true;
