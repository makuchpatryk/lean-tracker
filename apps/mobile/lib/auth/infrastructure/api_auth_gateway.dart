import 'dart:async';

import 'package:dio/dio.dart';

import '../../gen/auth/auth_client.dart';
import '../../gen/models/auth_exchange.dart';
import '../../gen/models/auth_flow.dart';
import '../../gen/models/auth_new_password.dart';
import '../../gen/models/auth_oauth_start.dart';
import '../../gen/models/auth_refresh.dart';
import '../../gen/models/auth_reset.dart';
import '../../gen/models/auth_sign_in.dart';
import '../../gen/models/auth_sign_up.dart';
import '../../gen/models/error_code.dart';
import '../../gen/models/oauth_provider.dart';
import '../../gen/models/oauth_purpose.dart';
import '../../gen/models/reauth_method.dart' as api;
import '../../gen/models/session.dart';
import '../../kernel/clock.dart';
import '../application/auth_gateway.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_status.dart';
import '../domain/email.dart';
import '../domain/password.dart';
import 'api_auth_failure.dart';
import 'auth_callback.dart';
import 'auth_session_store.dart';

/// How long the app waits for the browser to bring the user back after a Google or Apple re-authentication.
const reauthTimeout = Duration(minutes: 3);

/// How long before its end an access token is refreshed.
const refreshMargin = Duration(seconds: 30);

/// [AuthGateway] over the API's `/v1/auth` routes (AD22): the phone never talks to the auth provider. It holds
/// the session, keeps it in the secure storage and refreshes it. It never logs emails, passwords or tokens.
class ApiAuthGateway implements AuthGateway {
  /// [dio] calls the API without a token; [links] are the links that open the app; [openPage] shows a page in
  /// the browser; [callbackUrl] is the deep link the sign-in links come back to. The composition root passes
  /// them in, because a module never imports `app/`.
  ApiAuthGateway({
    required this._dio,
    required this._store,
    required this._openPage,
    required this._callbackUrl,
    required Stream<Uri> links,
    this._clock = const SystemClock(),
    this._reauthTimeout = reauthTimeout,
  }) {
    _restored = _restore();
    _links = links.listen(_onLink, onError: (Object _) {});
  }

  final Dio _dio;
  late final AuthClient _client = AuthClient(_dio);
  final AuthSessionStore _store;
  final Future<bool> Function(Uri page) _openPage;
  final String _callbackUrl;
  final Clock _clock;
  final Duration _reauthTimeout;

  final _status = StreamController<AuthStatus>.broadcast();
  final _accountGone = StreamController<void>.broadcast();
  final _linkFailures = StreamController<AuthFailure>.broadcast();
  late final StreamSubscription<Uri> _links;
  late final Future<void> _restored;

  AuthStatus _current = AuthStatus.loading;
  Session? _session;
  Future<String?>? _refreshing;

  /// The re-authentication that waits for the browser.
  Completer<AuthResult>? _reauth;

  @override
  Stream<AuthStatus> get status => _status.stream;

  @override
  AuthStatus get current => _current;

  @override
  Stream<void> get accountGone => _accountGone.stream;

  @override
  Stream<AuthFailure> get linkFailures => _linkFailures.stream;

  @override
  String? get currentUserId => _session?.userId;

  void dispose() {
    unawaited(_links.cancel());
    unawaited(_status.close());
    unawaited(_accountGone.close());
    unawaited(_linkFailures.close());
  }

  Future<void> _restore() async {
    _session = await _store.read();
    _emit(_session == null ? AuthStatus.signedOut : AuthStatus.signedIn);
  }

  void _emit(AuthStatus next) {
    _current = next;
    if (!_status.isClosed) _status.add(next);
  }

  /// Keeps [session]. When the storage refuses it, the user stays signed in until the app is closed.
  Future<void> _keep(Session session) async {
    _session = session;
    try {
      await _store.write(session);
    } on Exception {
      // Nothing to do: the session in memory works.
    }
  }

  /// Starts [session] and tells the app. When it belongs to another user than the running one, the app sees a
  /// sign-out in between, so nothing keeps showing the data of the first user (BR-001).
  Future<void> _start(
    Session session, [
    AuthStatus status = AuthStatus.signedIn,
  ]) async {
    final previous = _session?.userId;
    await _keep(session);
    if (previous != null && previous != session.userId) {
      _emit(AuthStatus.signedOut);
    }
    _emit(status);
  }

  /// Forgets the session on this phone.
  Future<void> _end() async {
    _session = null;
    try {
      await _store.clear();
    } on Exception {
      // The session in memory is gone; a stored one is refused by the API at the next start.
    }
    _emit(AuthStatus.signedOut);
  }

  @override
  Future<String?> accessToken() async {
    await _restored;
    final session = _session;
    if (session == null) return null;
    if (_isValid(session, margin: refreshMargin)) return session.accessToken;
    // One refresh at a time: a refresh token works once, so a second call would end the session.
    return _refreshing ??= _refresh(
      session,
    ).whenComplete(() => _refreshing = null);
  }

  bool _isValid(Session session, {Duration margin = Duration.zero}) =>
      session.expiresAt.isAfter(_clock.now().add(margin));

  /// Only a clear refusal of the API ends the session. When it does not answer, the user stays signed in and
  /// the call goes without a token once the old one has expired; sync tries again later (analysis Q8).
  Future<String?> _refresh(Session session) async {
    Object failure;
    try {
      final fresh = await _client.authRefresh(
        body: AuthRefresh(refreshToken: session.refreshToken),
      );
      // Signed out or signed in again meanwhile: the answer belongs to a session that is over.
      if (!identical(_session, session)) return _session?.accessToken;
      await _keep(fresh);
      return fresh.accessToken;
    } on Exception catch (e) {
      failure = e;
    } on TypeError catch (e) {
      failure = e; // an answer that is not the contract
    }
    if (!identical(_session, session)) return _session?.accessToken;
    if (failure is DioException && failure.response?.statusCode == 401) {
      switch (apiErrorCode(failure)) {
        case ErrorCode.accountDeleted:
          // The session stays until the app has wiped the data of this user and signs out (FR-016).
          _accountGone.add(null);
          return null;
        case ErrorCode.unauthorized:
          await _end();
          return null;
        default:
          break; // not an answer of the API, for example a captive portal
      }
    }
    return _isValid(session) ? session.accessToken : null;
  }

  /// Runs an action and turns whatever it throws into a failure value.
  Future<AuthResult> _guard(Future<AuthResult> Function() action) async {
    try {
      return await action();
    } on Exception catch (e) {
      return AuthError(mapApiAuthError(e));
    } on TypeError {
      return const AuthError(UnknownAuthFailure());
    }
  }

  @override
  Future<AuthResult> signUp(Email email, Password password) => _guard(() async {
    final result = await _client.authSignUp(
      body: AuthSignUp(
        email: email.value,
        password: password.value,
        deviceKey: await _store.deviceKey(),
      ),
    );
    final session = result.session;
    if (session == null) {
      _emit(AuthStatus.awaitingConfirmation);
    } else {
      await _start(session);
    }
    return const AuthOk();
  });

  @override
  Future<AuthResult> signIn(Email email, Password password) => _guard(() async {
    await _start(
      await _client.authSignIn(
        body: AuthSignIn(email: email.value, password: password.value),
      ),
    );
    return const AuthOk();
  });

  @override
  Future<AuthResult> signInWithProvider(SocialProvider provider) =>
      _openProvider(provider, OauthPurpose.signin);

  /// Opens the page of [provider]; the rest happens when its link comes back ([_onLink]).
  Future<AuthResult> _openProvider(
    SocialProvider provider,
    OauthPurpose purpose,
  ) async {
    final result = await _guard(() async {
      final started = await _client.authOauthStart(
        body: AuthOauthStart(
          provider: switch (provider) {
            SocialProvider.google => OauthProvider.google,
            SocialProvider.apple => OauthProvider.apple,
          },
          purpose: purpose,
          deviceKey: await _store.deviceKey(),
        ),
      );
      return await _openPage(Uri.parse(started.url))
          ? const AuthOk()
          : const AuthError(SocialSignInFailed());
    });
    return switch (result) {
      AuthOk() || AuthError(failure: NoConnection()) => result,
      AuthError() => const AuthError(SocialSignInFailed()),
    };
  }

  @override
  Future<AuthResult> requestPasswordReset(Email email) => _guard(() async {
    await _client.authReset(
      body: AuthReset(email: email.value, deviceKey: await _store.deviceKey()),
    );
    return const AuthOk();
  });

  @override
  Future<AuthResult> setNewPassword(Password password) => _guard(() async {
    final token = await accessToken();
    if (token == null) {
      return AuthError(
        _session == null ? const UnknownAuthFailure() : const NoConnection(),
      );
    }
    await _clientWith(
      token,
    ).authSetPassword(body: AuthNewPassword(password: password.value));
    _emit(AuthStatus.signedIn);
    return const AuthOk();
  });

  /// The client with the token of the user, for the two routes that need one.
  AuthClient _clientWith(String token) => AuthClient(
    _dio.clone(
      options: _dio.options.copyWith(
        headers: {..._dio.options.headers, 'Authorization': 'Bearer $token'},
      ),
    ),
  );

  /// Signs out on this phone at once, network or not. The API is told in the background, best effort.
  @override
  Future<AuthResult> signOut() async {
    final session = _session;
    await _end();
    if (session != null && _isValid(session)) {
      unawaited(
        _guard(() async {
          await _clientWith(session.accessToken).authSignOut();
          return const AuthOk();
        }),
      );
    }
    return const AuthOk();
  }

  @override
  ReauthMethod? get reauthMethod => switch (_session?.reauthMethod) {
    null => null,
    api.ReauthMethod.google => ReauthMethod.google,
    api.ReauthMethod.apple => ReauthMethod.apple,
    api.ReauthMethod.password ||
    api.ReauthMethod.$unknown => ReauthMethod.password,
  };

  @override
  Future<AuthResult> reauthenticate(Password password) async {
    final email = _session?.email;
    if (email == null) return const AuthError(UnknownAuthFailure());
    return _guard(
      () async => _finishReauth(
        await _client.authSignIn(
          body: AuthSignIn(email: email, password: password.value),
        ),
      ),
    );
  }

  /// Takes over a session the user got by proving who they are again. One of another account is not kept: the
  /// user signs in again and nothing is deleted.
  Future<AuthResult> _finishReauth(Session fresh) async {
    if (fresh.userId != _session?.userId) {
      await _end();
      return const AuthError(NotYourAccount());
    }
    await _keep(fresh);
    return const AuthOk();
  }

  @override
  Future<AuthResult> reauthenticateWithProvider(SocialProvider provider) async {
    if (_session == null) return const AuthError(UnknownAuthFailure());
    // Only a link the API marks as a re-authentication completes it, so an old sign-in link cannot (FR-016).
    final returned = _reauth = Completer<AuthResult>();
    try {
      final opened = await _openProvider(provider, OauthPurpose.reauth);
      if (opened is AuthError) return opened;
      return await returned.future.timeout(
        _reauthTimeout,
        onTimeout: () => const AuthError(ReauthTimedOut()),
      );
    } finally {
      _reauth = null;
    }
  }

  /// A link opened the app: exchanges its code for a session. A failure never signs the user out.
  Future<void> _onLink(Uri link) async {
    final callback = AuthCallback.tryParse(link, callbackUrl: _callbackUrl);
    if (callback == null) return;
    await _restored;
    final result = switch (callback) {
      AuthCallbackFailed() => const AuthError(SocialSignInFailed()),
      AuthCallbackCode() => await _guard(() => _exchange(callback)),
    };
    final reauth = _reauth;
    if (result is! AuthError || _status.isClosed) return;
    if (reauth != null && !reauth.isCompleted) {
      reauth.complete(result);
    } else {
      _linkFailures.add(result.failure);
    }
  }

  Future<AuthResult> _exchange(AuthCallbackCode callback) async {
    final result = await _client.authExchange(
      body: AuthExchange(
        code: callback.code,
        state: callback.state,
        deviceKey: await _store.deviceKey(),
      ),
    );
    switch (result.flow) {
      case AuthFlow.recovery:
        await _start(result.session, AuthStatus.recovering);
      case AuthFlow.signin || AuthFlow.signup:
        await _start(result.session);
      case AuthFlow.reauth:
        // Signed out while the browser was open: there is nobody to re-authenticate.
        if (_session == null) return const AuthOk();
        final outcome = await _finishReauth(result.session);
        final reauth = _reauth;
        if (outcome is AuthOk && reauth != null && !reauth.isCompleted) {
          reauth.complete(outcome);
        }
        return outcome;
      case AuthFlow.$unknown:
        return const AuthError(UnknownAuthFailure());
    }
    return const AuthOk();
  }
}
