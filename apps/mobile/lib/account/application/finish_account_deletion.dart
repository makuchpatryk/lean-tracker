import '../domain/account_result.dart';
import 'ports.dart';

/// Finishes a deletion that stopped half way (FR-016): the server has already removed the rows and refuses
/// the account with `ACCOUNT_DELETED`, but the user may still exist at the auth provider. `DELETE /v1/account`
/// stays open to such an account and is safe to repeat: an account deleted in full answers as deleted. No
/// re-authentication: the server already holds the account as deleted, this only completes it.
class FinishAccountDeletion {
  const FinishAccountDeletion(this._api);

  final AccountApi _api;

  Future<ServerDeleteOutcome> call() => _api.deleteAccount();
}
