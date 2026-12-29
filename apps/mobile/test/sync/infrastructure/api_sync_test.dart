import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/gen/models/sync_collection.dart';
import 'package:lean_tracker/gen/models/sync_entry_page.dart';
import 'package:lean_tracker/gen/models/sync_pull_result.dart';
import 'package:lean_tracker/gen/models/sync_push.dart';
import 'package:lean_tracker/gen/models/sync_push_result.dart';
import 'package:lean_tracker/gen/models/sync_rejection.dart';
import 'package:lean_tracker/gen/models/sync_rejection_code.dart';
import 'package:lean_tracker/gen/models/sync_changes.dart';
import 'package:lean_tracker/gen/models/sync_settings.dart';
import 'package:lean_tracker/gen/sync/sync_client.dart';
import 'package:lean_tracker/network/missing_token.dart';
import 'package:lean_tracker/sync/application/sync_api.dart';
import 'package:lean_tracker/sync/infrastructure/api_sync.dart';

const _entry = <String, Object?>{
  'id': '11111111-1111-4111-8111-111111111111',
  'entry_date': '2026-12-10',
  'meal': 'lunch',
  'product_name': 'Oats',
  'source': 'off',
  'base_unit': 'g',
  'kcal_per_100': 370.0,
  'protein_per_100': 13.0,
  'fat_per_100': 7.0,
  'carbs_per_100': 60.0,
  'quantity': 80.0,
  'unit': 'g',
  'updated_at': '2026-12-10T12:00:00.000Z',
};

const _meal = <String, Object?>{
  'id': 'second_breakfast',
  'name': 'Brunch',
  'position': 1,
  'updated_at': '2026-12-10T12:00:00.000Z',
};

const _goals = <String, Object?>{
  'goal_kcal': 2000,
  'goal_protein_g': 100,
  'goal_fat_g': 60,
  'goal_carbs_g': 250,
  'updated_at': '2026-12-10T12:00:00.000Z',
};

DioException _dioError(DioExceptionType type, {int? status}) => DioException(
  requestOptions: RequestOptions(path: '/x'),
  type: type,
  response: status == null
      ? null
      : Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: status,
        ),
);

class _FakeClient implements SyncClient {
  Object? error;
  SyncPush? pushed;
  ({int cursor, String? entriesFrom})? pulled;
  ({String from, String to, String? after})? read;

  SyncPushResult pushResult = const SyncPushResult(
    rejected: [],
    serverVersions: SyncChanges(
      entries: [],
      products: [],
      favorites: [],
      recents: [],
      meals: [],
    ),
  );
  SyncPullResult? pullResult;
  SyncEntryPage? entryPage;

  void _maybeThrow() {
    if (error != null) throw error!;
  }

  @override
  Future<SyncPushResult> syncPush({required SyncPush body}) async {
    _maybeThrow();
    pushed = body;
    return pushResult;
  }

  @override
  Future<SyncPullResult> syncPull({
    required int cursor,
    String? entriesFrom,
  }) async {
    _maybeThrow();
    pulled = (cursor: cursor, entriesFrom: entriesFrom);
    return pullResult!;
  }

  @override
  Future<SyncEntryPage> syncEntries({
    required String from,
    required String to,
    String? after,
  }) async {
    _maybeThrow();
    read = (from: from, to: to, after: after);
    return entryPage!;
  }
}

void main() {
  late _FakeClient client;
  late ApiSync api;

  setUp(() {
    client = _FakeClient();
    api = ApiSync(client);
  });

  group('push', () {
    test('turns the batch into the typed body', () async {
      await api.push({
        'entries': [_entry],
        'settings': [_goals],
      });

      expect(client.pushed!.entries!.single.productName, 'Oats');
      expect(client.pushed!.entries!.single.entryDate, '2026-12-10');
      expect(client.pushed!.settings!.goalKcal, 2000);
      expect(client.pushed!.products, isNull);
    });

    test('sends the meals in the typed body (BR-005)', () async {
      await api.push({
        'meals': [_meal],
      });

      final meal = client.pushed!.meals!.single;
      expect(meal.id, 'second_breakfast');
      expect(meal.name, 'Brunch');
      expect(meal.position, 1);
      expect(meal.deletedAt, isNull);
    });

    test('sends the entry date as a plain day, not a timestamp', () async {
      await api.push({
        'entries': [_entry],
      });

      expect(
        client.pushed!.entries!.single.toJson()['entry_date'],
        '2026-12-10',
      );
    });

    test('maps rejections and server versions back to JSON', () async {
      client.pushResult = SyncPushResult(
        rejected: const [
          SyncRejection(
            collection: SyncCollection.products,
            key: 'p1',
            code: SyncRejectionCode.duplicateBarcode,
          ),
        ],
        serverVersions: SyncChanges(
          entries: const [],
          products: const [],
          favorites: const [],
          recents: const [],
          meals: const [],
          settings: SyncSettings.fromJson(_goals),
        ),
      );

      final result = await api.push({});

      final value = (result as ApiOk<PushResponse>).value;
      expect(value.rejected.single.collection, 'products');
      expect(value.rejected.single.key, 'p1');
      expect(value.rejected.single.code, 'DUPLICATE_BARCODE');
      expect(value.versions['settings']!.single['goal_kcal'], 2000);
      expect(value.versions['entries'], isEmpty);
    });
  });

  group('pull', () {
    test(
      'passes the cursor and the window and maps every collection',
      () async {
        client.pullResult = SyncPullResult.fromJson({
          'entries': [_entry],
          'products': <Object?>[],
          'favorites': <Object?>[],
          'recents': <Object?>[],
          'meals': <Object?>[],
          'settings': _goals,
          'next_cursor': 42,
          'has_more': true,
        });

        final result = await api.pull(cursor: 7, entriesFrom: '2026-12-04');

        final page = (result as ApiOk<PullPage>).value;
        expect(client.pulled, (cursor: 7, entriesFrom: '2026-12-04'));
        expect(page.nextCursor, 42);
        expect(page.hasMore, isTrue);
        expect(page.changes['entries']!.single['id'], _entry['id']);
        expect(page.changes['settings']!.single['goal_kcal'], 2000);
      },
    );

    test('maps the meals of a page back to JSON (BR-005)', () async {
      client.pullResult = SyncPullResult.fromJson({
        'entries': <Object?>[],
        'products': <Object?>[],
        'favorites': <Object?>[],
        'recents': <Object?>[],
        'meals': [_meal],
        'next_cursor': 3,
        'has_more': false,
      });

      final result = await api.pull(cursor: 0);

      final meals = (result as ApiOk<PullPage>).value.changes['meals']!;
      expect(meals.single['id'], 'second_breakfast');
      expect(meals.single['name'], 'Brunch');
      expect(meals.single['position'], 1);
    });

    test('a page without settings has none', () async {
      client.pullResult = SyncPullResult.fromJson({
        'entries': <Object?>[],
        'products': <Object?>[],
        'favorites': <Object?>[],
        'recents': <Object?>[],
        'meals': <Object?>[],
        'next_cursor': 0,
        'has_more': false,
      });

      final result = await api.pull(cursor: 0);

      expect((result as ApiOk<PullPage>).value.changes['settings'], isEmpty);
    });
  });

  group('entries', () {
    test('passes the range and keyset and maps the page', () async {
      client.entryPage = SyncEntryPage.fromJson({
        'items': [_entry],
        'next_after': 'k2',
        'has_older': true,
      });

      final result = await api.entries(
        from: '2026-11-01',
        to: '2026-11-30',
        after: 'k1',
      );

      final page = (result as ApiOk<EntriesPage>).value;
      expect(client.read, (from: '2026-11-01', to: '2026-11-30', after: 'k1'));
      expect(page.items.single['entry_date'], '2026-12-10');
      expect(page.nextAfter, 'k2');
      expect(page.hasOlder, isTrue);
    });
  });

  group('errors', () {
    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.connectionError,
    ]) {
      test('$type is offline', () async {
        client.error = _dioError(type);

        expect(await api.push({}), isA<ApiOffline<PushResponse>>());
        expect(await api.pull(cursor: 0), isA<ApiOffline<PullPage>>());
        expect(
          await api.entries(from: 'a', to: 'b'),
          isA<ApiOffline<EntriesPage>>(),
        );
      });
    }

    test(
      '401 to a request without a token is offline, so sync tries again',
      () async {
        final error = _dioError(DioExceptionType.badResponse, status: 401);
        markWithoutToken(error.requestOptions);
        client.error = error;

        expect(await api.push({}), isA<ApiOffline<PushResponse>>());
        expect(await api.pull(cursor: 0), isA<ApiOffline<PullPage>>());
      },
    );

    test('401 is unauthorized', () async {
      client.error = _dioError(DioExceptionType.badResponse, status: 401);

      expect(await api.push({}), isA<ApiUnauthorized<PushResponse>>());
    });

    test(
      '401 with the ACCOUNT_DELETED code is account deleted, not unauthorized',
      () async {
        client.error = DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: '/x'),
            statusCode: 401,
            data: {
              'code': 'ACCOUNT_DELETED',
              'message': 'The account was deleted.',
            },
          ),
        );

        expect(await api.pull(cursor: 0), isA<ApiAccountDeleted<PullPage>>());
      },
    );

    test('401 with another code stays unauthorized', () async {
      client.error = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 401,
          data: {'code': 'UNAUTHORIZED', 'message': 'Sign in required.'},
        ),
      );

      expect(await api.pull(cursor: 0), isA<ApiUnauthorized<PullPage>>());
    });

    test('400, 500 and cancellations are failed', () async {
      for (final error in [
        _dioError(DioExceptionType.badResponse, status: 400),
        _dioError(DioExceptionType.badResponse, status: 500),
        _dioError(DioExceptionType.cancel),
      ]) {
        client.error = error;

        expect(await api.pull(cursor: 0), isA<ApiFailed<PullPage>>());
      }
    });

    test('a body that is not the contract is failed', () async {
      client.error = const FormatException('bad');

      expect(await api.push({}), isA<ApiFailed<PushResponse>>());
    });

    test('a row that is not valid JSON of the contract is failed', () async {
      expect(
        await api.push({
          'entries': [
            {'id': 5},
          ],
        }),
        isA<ApiFailed<PushResponse>>(),
      );
    });
  });
}
