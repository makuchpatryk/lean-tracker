import '../domain/account_result.dart';

/// Re-authentication of the signed-in user, implemented over the identity service in `app/` (FR-016).
abstract interface class Reauthenticator {
  /// The way this account proves itself, or null when nobody is signed in.
  Future<ReauthKind?> kind();

  Future<ReauthOutcome> withPassword(String password);

  Future<ReauthOutcome> withProvider(ReauthKind kind);
}

/// The server side of the deletion: `DELETE /v1/account` (FR-016).
abstract interface class AccountApi {
  Future<ServerDeleteOutcome> deleteAccount();
}

/// Removes every local row of the user and the reminders (FR-016). Runs only after the server deleted the
/// account.
abstract interface class LocalDataCleaner {
  Future<void> wipe();
}

/// Ends the local session: the phone signs out (FR-016). Runs after the server deleted the account.
abstract interface class LocalSession {
  Future<void> end();
}
