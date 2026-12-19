import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../application/auth_gateway.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_status.dart';
import '../domain/email.dart';
import '../domain/password.dart';
import 'auth_adapter.dart';
import 'auth_error_mapping.dart';

/// [AuthGateway] over Supabase Auth. It never logs emails, passwords or tokens.
/// How long the app waits for the browser to bring the user back after a Google or Apple re-authentication.
const reauthTimeout = Duration(minutes: 3);

/// Whether a sign-in at [after] happened after the one at [before] (both the server's `last_sign_in_at`), so
/// it is a new sign-in and not an earlier one replayed by the SDK (FR-016). A missing time is never fresh.
bool isFreshSignIn({required DateTime? before, required DateTime? after}) =>
    before != null && after != null && after.isAfter(before);

/// The first signedIn of [events] whose user signed in after [before]. Earlier events and errors are skipped:
/// the SDK's stream replays them to every new listener. Throws [TimeoutException] when none comes in [timeout].
Future<AuthState> waitForFreshSignIn(
  Stream<AuthState> events, {
  required DateTime before,
  required Duration timeout,
}) => events
    .handleError((Object _) {})
    .firstWhere(
      (s) =>
          s.event == AuthChangeEvent.signedIn &&
          isFreshSignIn(
            before: before,
            after: switch (s.session) {
              final session? => _signInTime(session.user),
              null => null,
            },
          ),
    )
    .timeout(timeout);

/// The server's time of the user's last sign-in, or null when the SDK does not have it.
DateTime? _signInTime(User user) => DateTime.tryParse(user.lastSignInAt ?? '');

class SupabaseAuthGateway implements AuthAdapter {
  /// [callbackUrl] is the deep link the Auth emails and OAuth redirect to; the composition root passes
  /// it in, because a module never imports `app/`.
  SupabaseAuthGateway(this._auth, this._callbackUrl) {
    _current = _auth.currentSession == null
        ? AuthStatus.signedOut
        : AuthStatus.signedIn;
    // gotrue reports a failed session refresh (for example offline) as an error of this stream; without a
    // handler it would surface as an unhandled zone error. The status stays as it is: the SDK retries the
    // refresh and emits signedOut itself when the session cannot be recovered.
    _subscription = _auth.onAuthStateChange.listen(
      _onAuthState,
      onError: (Object _) {},
    );
  }

  final GoTrueClient _auth;
  final String _callbackUrl;
  final _controller = StreamController<AuthStatus>.broadcast();
  final _accountGone = StreamController<void>.broadcast();
  late final StreamSubscription<AuthState> _subscription;
  late AuthStatus _current;

  @override
  Stream<AuthStatus> get status => _controller.stream;

  @override
  AuthStatus get current => _current;

  @override
  String? get currentUserId => _auth.currentUser?.id;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    unawaited(_controller.close());
    unawaited(_accountGone.close());
  }

  void _emit(AuthStatus next) {
    _current = next;
    _controller.add(next);
  }

  /// A recovery session stays "recovering" until the new password is stored or the user signs out, so a
  /// token refresh cannot drop the user out of the new-password screen.
  void _onAuthState(AuthState state) {
    final hasSession = state.session != null;
    switch (state.event) {
      case AuthChangeEvent.passwordRecovery:
        _emit(AuthStatus.recovering);
      case AuthChangeEvent.signedOut:
        _emit(AuthStatus.signedOut);
      case AuthChangeEvent.userUpdated:
        if (hasSession) _emit(AuthStatus.signedIn);
      case AuthChangeEvent.signedIn ||
          AuthChangeEvent.tokenRefreshed ||
          AuthChangeEvent.initialSession:
        if (hasSession && _current != AuthStatus.recovering) {
          _emit(AuthStatus.signedIn);
        } else if (!hasSession &&
            state.event == AuthChangeEvent.initialSession &&
            _current != AuthStatus.awaitingConfirmation) {
          _emit(AuthStatus.signedOut);
        }
      default:
        break;
    }
  }

  @override
  Stream<void> get accountGone => _accountGone.stream;

  @override
  Future<String?> accessToken() async {
    try {
      return (await _auth.getSession())?.accessToken;
    } on AuthException catch (e) {
      // The token refresh says the user is gone: the account was deleted elsewhere (FR-016).
      if (e.code == 'user_not_found') _accountGone.add(null);
      return null;
    }
  }

  @override
  Future<AuthResult> signUp(Email email, Password password) async {
    try {
      final response = await _auth.signUp(
        email: email.value,
        password: password.value,
        emailRedirectTo: _callbackUrl,
      );
      if (isExistingUserSignUp(response.user?.identities?.length)) {
        return const AuthError(EmailAlreadyRegistered());
      }
      if (response.session == null) _emit(AuthStatus.awaitingConfirmation);
      return const AuthOk();
    } on Exception catch (e) {
      return AuthError(mapAuthException(e));
    }
  }

  @override
  Future<AuthResult> signIn(Email email, Password password) async {
    try {
      await _auth.signInWithPassword(
        email: email.value,
        password: password.value,
      );
      return const AuthOk();
    } on Exception catch (e) {
      return AuthError(mapAuthException(e));
    }
  }

  @override
  Future<AuthResult> signInWithProvider(SocialProvider provider) async {
    try {
      final launched = await _auth.signInWithOAuth(switch (provider) {
        SocialProvider.google => OAuthProvider.google,
        SocialProvider.apple => OAuthProvider.apple,
      }, redirectTo: _callbackUrl);
      return launched ? const AuthOk() : const AuthError(SocialSignInFailed());
    } on Exception catch (e) {
      final failure = mapAuthException(e);
      return AuthError(
        failure is NoConnection ? failure : const SocialSignInFailed(),
      );
    }
  }

  @override
  Future<AuthResult> requestPasswordReset(Email email) async {
    try {
      await _auth.resetPasswordForEmail(email.value, redirectTo: _callbackUrl);
      return const AuthOk();
    } on Exception catch (e) {
      return AuthError(mapAuthException(e));
    }
  }

  @override
  Future<AuthResult> setNewPassword(Password password) async {
    try {
      await _auth.updateUser(UserAttributes(password: password.value));
      _emit(AuthStatus.signedIn);
      return const AuthOk();
    } on Exception catch (e) {
      return AuthError(mapAuthException(e));
    }
  }

  @override
  Future<AuthResult> signOut() async {
    try {
      await _auth.signOut();
      // No session (check-email "Back to sign in") emits no SDK event, so say it here.
      _emit(AuthStatus.signedOut);
      return const AuthOk();
    } on Exception catch (e) {
      // A deleted account cannot sign out on the server; the local session is gone all the same.
      if (_auth.currentSession == null) {
        _emit(AuthStatus.signedOut);
      }
      return AuthError(mapAuthException(e));
    }
  }

  @override
  ReauthMethod? get reauthMethod {
    final user = _auth.currentUser;
    if (user == null) return null;
    final providers = {for (final i in user.identities ?? const []) i.provider};
    if (providers.contains('email')) return ReauthMethod.password;
    if (providers.contains('google')) return ReauthMethod.google;
    if (providers.contains('apple')) return ReauthMethod.apple;
    return ReauthMethod.password;
  }

  @override
  Future<AuthResult> reauthenticate(Password password) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      return const AuthError(UnknownAuthFailure());
    }
    try {
      final response = await _auth.signInWithPassword(
        email: email,
        password: password.value,
      );
      if (response.user?.id != user.id) {
        await _signOutOfOtherAccount();
        return const AuthError(NotYourAccount());
      }
      return const AuthOk();
    } on Exception catch (e) {
      return AuthError(mapAuthException(e));
    }
  }

  @override
  Future<AuthResult> reauthenticateWithProvider(SocialProvider provider) async {
    final user = _auth.currentUser;
    if (user == null) return const AuthError(UnknownAuthFailure());
    // The server's time of the last sign-in, before the browser opens: only a sign-in after it proves the
    // user again (FR-016). Without it nothing can be told apart, so nothing is deleted.
    final before = _signInTime(user);
    if (before == null) return const AuthError(SocialSignInFailed());
    try {
      final launched = await _auth.signInWithOAuth(switch (provider) {
        SocialProvider.google => OAuthProvider.google,
        SocialProvider.apple => OAuthProvider.apple,
      }, redirectTo: _callbackUrl);
      if (!launched) return const AuthError(SocialSignInFailed());
      // OAuth replaces the session when the browser returns through the deep link (PRD D-72). The SDK's
      // stream replays every earlier event and error to a new listener, so an old signedIn of this user is
      // skipped by its sign-in time and errors are skipped too: only the timeout ends the wait without one.
      final state = await waitForFreshSignIn(
        _auth.onAuthStateChange,
        before: before,
        timeout: reauthTimeout,
      );
      if (state.session?.user.id != user.id) {
        await _signOutOfOtherAccount();
        return const AuthError(NotYourAccount());
      }
      return const AuthOk();
    } on TimeoutException {
      return const AuthError(ReauthTimedOut());
    } on Exception catch (e) {
      final failure = mapAuthException(e);
      return AuthError(
        failure is NoConnection ? failure : const SocialSignInFailed(),
      );
    }
  }

  /// The session now belongs to another account: it is not kept, the user signs in again.
  Future<void> _signOutOfOtherAccount() async {
    try {
      await _auth.signOut();
    } on Exception {
      // Local sign-out still happens below.
    }
    _emit(AuthStatus.signedOut);
  }
}
