/// Why an auth action failed. Inner layers return these; only presentation maps them to text (AD5).
sealed class AuthFailure {
  const AuthFailure();
}

/// The email is not shaped like an address.
final class InvalidEmail extends AuthFailure {
  const InvalidEmail();
}

/// The password has fewer than 8 characters.
final class PasswordTooShort extends AuthFailure {
  const PasswordTooShort();
}

/// The repeated password differs from the password (sign-up screen).
final class PasswordsDoNotMatch extends AuthFailure {
  const PasswordsDoNotMatch();
}

/// Sign-up found an account with this email.
final class EmailAlreadyRegistered extends AuthFailure {
  const EmailAlreadyRegistered();
}

/// Email and password do not match an account.
final class WrongCredentials extends AuthFailure {
  const WrongCredentials();
}

/// The account exists but its email is not confirmed yet.
final class EmailNotConfirmed extends AuthFailure {
  const EmailNotConfirmed();
}

/// The network is unreachable.
final class NoConnection extends AuthFailure {
  const NoConnection();
}

/// Google or Apple sign-in failed or was cancelled.
final class SocialSignInFailed extends AuthFailure {
  const SocialSignInFailed();
}

/// Re-authentication ended with another account than the signed-in one (FR-016): the user is signed out
/// and the account is not touched.
final class NotYourAccount extends AuthFailure {
  const NotYourAccount();
}

/// Re-authentication with Google or Apple was not finished in time (the user did not return from the
/// browser).
final class ReauthTimedOut extends AuthFailure {
  const ReauthTimedOut();
}

/// Anything else. The cause is not shown to the user.
final class UnknownAuthFailure extends AuthFailure {
  const UnknownAuthFailure();
}
