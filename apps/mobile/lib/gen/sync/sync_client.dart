// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/sync_entry_page.dart';
import '../models/sync_pull_result.dart';
import '../models/sync_push.dart';
import '../models/sync_push_result.dart';

part 'sync_client.g.dart';

@RestApi()
abstract class SyncClient {
  factory SyncClient(Dio dio, {String? baseUrl}) = _SyncClient;

  /// Send changed records of all synced collections in one batch; at most 500 records in total (FR-013).
  ///
  /// Last writer wins by updated_at (recents by last_used_at), whole record. A time later than the server clock is clamped to now. Accepted records are not echoed; server_versions holds the records for which the server kept its own version (lost conflict, rejection with an existing record, clamped time). The caller is the user in the token; a record id of another user is rejected with FORBIDDEN. A user may hold at most 10000 entries, 2000 own products, 2000 favorites and 100 meals, deleted rows (tombstones) counted (x-user-limits on SyncPush); a push that would pass one is refused as a whole with 409 QUOTA_EXCEEDED and nothing in it is stored. A user may push at most 20 times a minute (429 RATE_LIMITED); when the limiter is not available the push is refused with 503 SERVICE_UNAVAILABLE. The client keeps its pending rows and retries later.
  @POST('/v1/sync/push')
  Future<SyncPushResult> syncPush({
    @Body() required SyncPush body,
  });

  /// Records changed after a server cursor, at most 500 per page, in cursor order (FR-013).
  ///
  /// Start with cursor 0. entries_from limits diary entries to that date and later (a new device asks for the last 7 days first); the other collections are always complete. Repeat with next_cursor while has_more.
  ///
  /// [entriesFrom] - yyyy-MM-dd.
  @GET('/v1/sync/pull')
  Future<SyncPullResult> syncPull({
    @Query('cursor') required int cursor,
    @Query('entries_from') String? entriesFrom,
  });

  /// Diary entries of a date range, newest first, for older history and days not yet on the device (FR-013).
  ///
  /// Deleted entries are included as tombstones. Pass next_after as after to read the next page of the same range. has_older tells whether entries before from exist.
  ///
  /// [from] - yyyy-MM-dd.
  ///
  /// [to] - yyyy-MM-dd.
  ///
  /// [after] - Opaque keyset from a previous page.
  @GET('/v1/sync/entries')
  Future<SyncEntryPage> syncEntries({
    @Query('from') required String from,
    @Query('to') required String to,
    @Query('after') String? after,
  });
}
