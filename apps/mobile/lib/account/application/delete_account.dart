import '../domain/account_result.dart';
import 'ports.dart';

/// Deletes the account at once and for good (FR-016, BR-016): re-authenticates, asks the server, and only
/// after the server has deleted the account removes the local data and signs out. On any failure the
/// local data stays, so the user can try again.
class DeleteAccount {
  const DeleteAccount({
    required this._reauth,
    required this._api,
    required this._cleaner,
    required this._session,
  });

  final Reauthenticator _reauth;
  final AccountApi _api;
  final LocalDataCleaner _cleaner;
  final LocalSession _session;

  /// How the user proves themselves: the password, or the provider the account was created with.
  Future<ReauthKind?> reauthKind() => _reauth.kind();

  Future<DeleteAccountResult> withPassword(String password) =>
      _afterReauth(() => _reauth.withPassword(password));

  Future<DeleteAccountResult> withProvider(ReauthKind kind) =>
      _afterReauth(() => _reauth.withProvider(kind));

  Future<DeleteAccountResult> _afterReauth(
    Future<ReauthOutcome> Function() reauthenticate,
  ) async {
    final outcome = await reauthenticate();
    switch (outcome) {
      case ReauthOutcome.ok:
        break;
      case ReauthOutcome.wrongPassword:
        return DeleteAccountResult.wrongPassword;
      case ReauthOutcome.wrongAccount:
        return DeleteAccountResult.wrongAccount;
      case ReauthOutcome.cancelled:
        return DeleteAccountResult.cancelled;
      case ReauthOutcome.offline:
        return DeleteAccountResult.offline;
      case ReauthOutcome.failed:
        return DeleteAccountResult.failed;
    }
    return switch (await _api.deleteAccount()) {
      ServerDeleteOutcome.deleted => _finish(),
      ServerDeleteOutcome.offline => DeleteAccountResult.offline,
      ServerDeleteOutcome.failed => DeleteAccountResult.failed,
    };
  }

  /// The server has deleted the account: the phone forgets it. Local data goes first, so a failure of
  /// the sign-out cannot leave data of a deleted account behind.
  Future<DeleteAccountResult> _finish() async {
    await _cleaner.wipe();
    await _session.end();
    return DeleteAccountResult.deleted;
  }
}
