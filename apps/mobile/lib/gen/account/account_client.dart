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
  /// Deletes the user's rows (own products, diary entries, meals, favorites, recents, settings) and marks the account deleted in one transaction, then deletes the user at the auth provider. From then on every other operation answers 401 ACCOUNT_DELETED for the user's tokens; this one stays open, so repeating it finishes a deletion that stopped half way: no rows left and an auth user already gone both count as success. The caller is the user in the token. The token must come from a sign-in of the last 10 minutes (auth_time, or the newest amr timestamp), otherwise 403 REAUTH_REQUIRED; a token without either value is refused too. An account already marked deleted skips this check, so a half-done deletion can be finished.
  @DELETE('/v1/account')
  Future<void> deleteAccount();
}
