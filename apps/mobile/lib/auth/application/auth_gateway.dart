import '../domain/auth_failure.dart';
import '../domain/auth_status.dart';
import '../domain/email.dart';
import '../domain/password.dart';

/// Social identity providers offered on the login screen (FR-001).
enum SocialProvider { google, apple }

/// Result of an auth action. Failures are values, never exceptions (CODE_QUALITY: errors).
sealed class AuthResult {
  const AuthResult();
}

final class AuthOk extends AuthResult {
  const AuthOk();
}

final class AuthError extends AuthResult {
  const AuthError(this.failure);

  final AuthFailure failure;
}

/// How the signed-in user proves who they are again before a sensitive action (FR-016): the password when
/// the account has one, otherwise the provider it was created with.
enum ReauthMethod { password, google, apple }

/// What the app needs to sign in. Declared here, implemented in `infrastructure` over the API's auth routes
/// (AD22), so use cases and screens know neither the API client nor the auth provider.
abstract interface class AuthGateway {
  /// Every change of [AuthStatus], after the first restored session.
  Stream<AuthStatus> get status;

  AuthStatus get current;

  /// The signed-in user's id, or null when signed out. Scopes the local data to one user (BR-001).
  String? get currentUserId;

  /// The current access token, refreshed when it is about to end. Null when signed out, and when it has
  /// ended and the API does not answer: then the user stays signed in and the call goes without a token.
  Future<String?> accessToken();

  Future<AuthResult> signUp(Email email, Password password);
  Future<AuthResult> signIn(Email email, Password password);
  Future<AuthResult> signInWithProvider(SocialProvider provider);
  Future<AuthResult> requestPasswordReset(Email email);
  Future<AuthResult> setNewPassword(Password password);
  Future<AuthResult> signOut();

  /// How the signed-in user re-authenticates, or null when signed out.
  ReauthMethod? get reauthMethod;

  /// Re-authenticates the signed-in user with the password. [AuthError] of [NotYourAccount] when the
  /// account is not the signed-in one (then the user is signed out).
  Future<AuthResult> reauthenticate(Password password);

  /// Re-authenticates with the provider in the browser. Completes when the app is back from the browser
  /// with the session; [ReauthTimedOut] when that does not happen in time.
  Future<AuthResult> reauthenticateWithProvider(SocialProvider provider);

  /// Fires when the session belongs to a user that no longer exists (deleted on another phone, FR-016). The
  /// listener wipes the data of the user and signs out; until then [currentUserId] stays.
  Stream<void> get accountGone;

  /// Why a link from an email or the browser did not sign the user in, when no call waits for it. The session
  /// is not changed by it.
  Stream<AuthFailure> get linkFailures;
}
