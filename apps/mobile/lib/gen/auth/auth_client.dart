// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/auth_exchange.dart';
import '../models/auth_new_password.dart';
import '../models/auth_oauth_start.dart';
import '../models/auth_refresh.dart';
import '../models/auth_reset.dart';
import '../models/auth_sign_in.dart';
import '../models/auth_sign_up.dart';
import '../models/auth_started.dart';
import '../models/exchange_result.dart';
import '../models/session.dart';
import '../models/sign_up_result.dart';

part 'auth_client.g.dart';

@RestApi()
abstract class AuthClient {
  factory AuthClient(Dio dio, {String? baseUrl}) = _AuthClient;

  /// Create an account with email and password (FR-001).
  ///
  /// The auth provider sends a confirmation email; its link opens the app with a code for /v1/auth/exchange (flow signup). session is present only when the provider needs no confirmation.
  @POST('/v1/auth/sign-up')
  Future<SignUpResult> authSignUp({
    @Body() required AuthSignUp body,
  });

  /// Sign in with email and password (FR-001).
  ///
  /// Every attempt counts, successful ones too - at most 10 per account and 50 per network address in 15 minutes (x-login-limits on AuthSignIn), then 429 RATE_LIMITED. When the attempts cannot be counted the sign-in still works and the auth provider's own limits apply.
  @POST('/v1/auth/sign-in')
  Future<Session> authSignIn({
    @Body() required AuthSignIn body,
  });

  /// Start a Google or Apple sign-in; the app opens the returned address in the browser (FR-001).
  ///
  /// The browser comes back to the app with a code and a state for /v1/auth/exchange.
  @POST('/v1/auth/oauth/start')
  Future<AuthStarted> authOauthStart({
    @Body() required AuthOauthStart body,
  });

  /// Exchange the code of a sign-in link for a session, once (FR-001).
  ///
  /// Used after Google or Apple, after the confirmation email and after the reset email. The state works once and for 10 minutes, and only with the device_key that started the flow.
  @POST('/v1/auth/exchange')
  Future<ExchangeResult> authExchange({
    @Body() required AuthExchange body,
  });

  /// Exchange a refresh token for a new session.
  ///
  /// Only a 401 ends the session. On any other answer the client keeps it and tries again later.
  @POST('/v1/auth/refresh')
  Future<Session> authRefresh({
    @Body() required AuthRefresh body,
  });

  /// Send the password reset email (FR-001).
  ///
  /// The answer is the same whether or not the email has an account. The link opens the app with a code for /v1/auth/exchange (flow recovery).
  @POST('/v1/auth/reset')
  Future<void> authReset({
    @Body() required AuthReset body,
  });

  /// Set a new password for the caller (FR-001).
  @PUT('/v1/auth/password')
  Future<void> authSetPassword({
    @Body() required AuthNewPassword body,
  });

  /// End the session of the caller's token; other devices stay signed in.
  @POST('/v1/auth/sign-out')
  Future<void> authSignOut();
}
