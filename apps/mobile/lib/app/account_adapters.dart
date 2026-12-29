import '../auth/auth.dart';
import '../account/account.dart';

/// The adapters of the account module over the identity service and the local data (AD9). The account
/// module imports neither `auth` nor `sync`; this file converts between their types.

/// Re-authentication over [AuthGateway] (FR-016, BR-016): a new sign-in through the API. Whether it is recent
/// enough is checked by the API alone, from the sign-in time in the new token (AD17).
class AuthReauthenticator implements Reauthenticator {
  const AuthReauthenticator(this._gateway);

  final AuthGateway _gateway;

  @override
  Future<ReauthKind?> kind() async => switch (_gateway.reauthMethod) {
    null => null,
    ReauthMethod.password => ReauthKind.password,
    ReauthMethod.google => ReauthKind.google,
    ReauthMethod.apple => ReauthKind.apple,
  };

  @override
  Future<ReauthOutcome> withPassword(String password) async {
    final parsed = Password.tryParse(password);
    // A value the rules refuse cannot be the account's password.
    if (parsed == null) return ReauthOutcome.wrongPassword;
    return _outcome(await _gateway.reauthenticate(parsed));
  }

  @override
  Future<ReauthOutcome> withProvider(ReauthKind kind) async {
    final provider = switch (kind) {
      ReauthKind.google => SocialProvider.google,
      ReauthKind.apple => SocialProvider.apple,
      ReauthKind.password => null,
    };
    if (provider == null) return ReauthOutcome.failed;
    return _outcome(await _gateway.reauthenticateWithProvider(provider));
  }

  static ReauthOutcome _outcome(AuthResult result) => switch (result) {
    AuthOk() => ReauthOutcome.ok,
    AuthError(:final failure) => switch (failure) {
      WrongCredentials() => ReauthOutcome.wrongPassword,
      NotYourAccount() => ReauthOutcome.wrongAccount,
      ReauthTimedOut() => ReauthOutcome.cancelled,
      NoConnection() => ReauthOutcome.offline,
      _ => ReauthOutcome.failed,
    },
  };
}

/// Ends the local session through the gateway (FR-016). The server has already deleted the user;
/// the gateway ends the local session whatever the server answers.
class GatewaySession implements LocalSession {
  const GatewaySession(this._gateway);

  final AuthGateway _gateway;

  @override
  Future<void> end() async {
    await _gateway.signOut();
  }
}

/// The local data of the signed-in user (FR-012, FR-016): everything [clearLocalUserDataProvider] forgets.
class LocalUserWipe implements LocalDataCleaner {
  const LocalUserWipe(this._clear);

  final Future<void> Function() _clear;

  @override
  Future<void> wipe() => _clear();
}
