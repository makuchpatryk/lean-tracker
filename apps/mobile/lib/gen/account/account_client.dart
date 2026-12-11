// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'account_client.g.dart';

@RestApi()
abstract class AccountClient {
  factory AccountClient(Dio dio, {String? baseUrl}) = _AccountClient;

  /// Delete the caller's account and all their data, at once and for good (FR-016, BR-016).
  ///
  /// Deletes the user's rows (own products, diary entries, favorites, recents, settings) in one transaction, then the user in Supabase Auth. Repeating the call finishes a deletion that stopped half way: no rows left and an Auth user already gone both count as success. The caller is the user in the token.
  @DELETE('/v1/account')
  Future<void> deleteAccount();
}
