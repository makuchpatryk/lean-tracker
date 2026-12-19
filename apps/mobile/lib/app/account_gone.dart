import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account.dart';
import '../auth/auth.dart';
import 'local_user_data.dart';

/// What the phone does when the account it is signed in to was deleted elsewhere (FR-016, analysis Q6):
/// the local data is wiped without a dialog about unsent changes (reminders and the Open Food Facts cache too), the session
/// ends, and the sign-in screen says why. Reached from the gateway (a refresh found no user) and from sync
/// (a 401 with ACCOUNT_DELETED). Only the first call does anything while it runs.
///
/// First it asks the server once to finish the deletion: when deleting the user at the auth provider failed
/// (502 ACCOUNT_DELETE_FAILED), the rows are gone but the user can still sign in, and only this call can
/// complete it. It is best effort: the wipe and the sign-out follow whatever it answers, and the next sign-in
/// tries again.
class AccountGone {
  AccountGone(this._ref);

  final Ref _ref;
  bool _running = false;

  Future<void> handle() async {
    final gateway = _ref.read(authGatewayProvider);
    if (_running || gateway.currentUserId == null) return;
    _running = true;
    try {
      _ref
          .read(signInNoticeProvider.notifier)
          .show(SignInNotice.accountDeleted);
      await _finishDeletion();
      await _ref.read(clearLocalUserDataProvider)();
      await gateway.signOut();
    } finally {
      _running = false;
    }
  }

  Future<void> _finishDeletion() async {
    try {
      await _ref.read(finishAccountDeletionProvider)();
    } on Object {
      // Best effort: the outcome does not change what happens next (FR-016).
    }
  }
}

final accountGoneProvider = Provider<AccountGone>(AccountGone.new);
