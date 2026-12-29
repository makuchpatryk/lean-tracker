import 'package:dio/dio.dart';

import '../../gen/models/sync_changes.dart';
import '../../gen/models/sync_entry.dart';
import '../../gen/models/sync_favorite.dart';
import '../../gen/models/sync_meal.dart';
import '../../gen/models/sync_own_product.dart';
import '../../gen/models/sync_push.dart';
import '../../gen/models/sync_recent.dart';
import '../../gen/models/sync_settings.dart';
import '../../gen/sync/sync_client.dart';
import '../../network/dio_errors.dart';
import '../../network/missing_token.dart';
import '../application/sync_api.dart';

typedef Rows = Map<String, List<Map<String, Object?>>>;

/// [SyncApi] over the generated sync client. Rows cross this boundary as contract JSON; the generated
/// models check their shape on the way. Bodies are never logged (CODE_QUALITY: security and privacy). A
/// failed call becomes an [ApiResult], never an exception (AD5): no network or a timeout is offline, a
/// 401 is unauthorized, everything else is failed. A 401 to a request without a token is offline too: the
/// session could not be refreshed now, which is no reason to stop.
class ApiSync implements SyncApi {
  const ApiSync(this._client);

  final SyncClient _client;

  @override
  Future<ApiResult<PushResponse>> push(Rows batch) => _guard(() async {
    final result = await _client.syncPush(body: _toPush(batch));
    return PushResponse(
      rejected: [
        for (final r in result.rejected)
          Rejection(
            collection: r.collection.json ?? '',
            key: r.key,
            code: r.code.json ?? '',
          ),
      ],
      versions: _toRows(result.serverVersions),
    );
  });

  @override
  Future<ApiResult<PullPage>> pull({
    required int cursor,
    String? entriesFrom,
  }) => _guard(() async {
    final page = await _client.syncPull(
      cursor: cursor,
      entriesFrom: entriesFrom,
    );
    return PullPage(
      changes: _toRows(
        SyncChanges(
          entries: page.entries,
          products: page.products,
          favorites: page.favorites,
          recents: page.recents,
          meals: page.meals,
          settings: page.settings,
        ),
      ),
      nextCursor: page.nextCursor,
      hasMore: page.hasMore,
    );
  });

  @override
  Future<ApiResult<EntriesPage>> entries({
    required String from,
    required String to,
    String? after,
  }) => _guard(() async {
    final page = await _client.syncEntries(from: from, to: to, after: after);
    return EntriesPage(
      items: [for (final e in page.items) e.toJson()],
      nextAfter: page.nextAfter,
      hasOlder: page.hasOlder,
    );
  });

  Future<ApiResult<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return ApiOk(await call());
    } on DioException catch (e) {
      return _failure(e);
    } on FormatException {
      return const ApiFailed();
    } on TypeError {
      return const ApiFailed();
    }
  }

  /// Chosen from the Dio type and the status, never from message text (AD5).
  static ApiResult<T> _failure<T>(DioException e) => switch (e.type) {
    _ when isOffline(e) => const ApiOffline(),
    DioExceptionType.badResponse
        when e.response?.statusCode == 401 && wasWithoutToken(e) =>
      const ApiOffline(),
    DioExceptionType.badResponse when e.response?.statusCode == 401 =>
      _isAccountDeleted(e.response?.data)
          ? const ApiAccountDeleted()
          : const ApiUnauthorized(),
    _ => const ApiFailed(),
  };

  /// The contract's error code of a 401 body. Only the code is read, never the message (AD5).
  static bool _isAccountDeleted(Object? body) =>
      body is Map && body['code'] == 'ACCOUNT_DELETED';

  static SyncPush _toPush(Rows batch) => SyncPush(
    entries: _list(batch['entries'], SyncEntry.fromJson),
    products: _list(batch['products'], SyncOwnProduct.fromJson),
    favorites: _list(batch['favorites'], SyncFavorite.fromJson),
    recents: _list(batch['recents'], SyncRecent.fromJson),
    meals: _list(batch['meals'], SyncMeal.fromJson),
    settings: switch (batch['settings']) {
      final rows? when rows.isNotEmpty => SyncSettings.fromJson(rows.last),
      _ => null,
    },
  );

  static List<T>? _list<T>(
    List<Map<String, Object?>>? rows,
    T Function(Map<String, Object?>) parse,
  ) => rows == null || rows.isEmpty ? null : [for (final r in rows) parse(r)];

  static Rows _toRows(SyncChanges c) => {
    'entries': [for (final e in c.entries) e.toJson()],
    'products': [for (final e in c.products) e.toJson()],
    'favorites': [for (final e in c.favorites) e.toJson()],
    'recents': [for (final e in c.recents) e.toJson()],
    'meals': [for (final e in c.meals) e.toJson()],
    'settings': [if (c.settings case final s?) s.toJson()],
  };
}
