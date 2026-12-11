import '../auth/auth.dart';
import '../account/account.dart';
import '../reminders/reminders.dart';
import '../sync/sync.dart';

/// The adapters of the account module over the identity service and the local data (AD9). The account
/// module imports neither `auth` nor `sync`; this file converts between their types.

/// Re-authentication over [AuthGateway] (FR-016, BR-016).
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

/// Ends the local session through the gateway (FR-016). The server has already deleted the user, so the
/// SDK's sign-out may fail on the network; the gateway still ends the local session.
class GatewaySession implements LocalSession {
  const GatewaySession(this._gateway);

  final AuthGateway _gateway;

  @override
  Future<void> end() async {
    await _gateway.signOut();
  }
}

/// The local data of the signed-in user and its reminders (FR-012, FR-016): the sync wipe, then the
/// reminders are cancelled and forgotten.
class LocalUserWipe implements LocalDataCleaner {
  const LocalUserWipe(this._wipe, this._clearReminders);

  final WipeUserData _wipe;
  final ClearReminders _clearReminders;

  @override
  Future<void> wipe() async {
    await _wipe();
    await _clearReminders();
  }
}
