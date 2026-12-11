/// How the user proves who they are again before the account is deleted (FR-016, BR-016). The account
/// module's own type: it does not import `auth` (AD3).
enum ReauthKind { password, google, apple }

/// What a re-authentication ended with.
enum ReauthOutcome {
  ok,

  /// The password is wrong: the dialog stays open, nothing is deleted.
  wrongPassword,

  /// The browser signed in another account; the session was dropped (BR-016).
  wrongAccount,

  /// The user left the browser or it took too long.
  cancelled,

  /// No connection.
  offline,

  /// Anything else.
  failed,
}

/// What deleting the account ended with. Only [deleted] changes anything on the phone.
enum DeleteAccountResult {
  deleted,
  wrongPassword,
  wrongAccount,
  cancelled,
  offline,
  failed,
}

/// What the server did with the delete call.
enum ServerDeleteOutcome { deleted, offline, failed }
