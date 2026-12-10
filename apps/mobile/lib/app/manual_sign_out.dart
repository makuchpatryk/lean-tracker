/// The manual sign-out (UF-006, FR-013): a last sync, a warning when changes are still unsent, then the
/// local data of the user is deleted and the session ended. The steps are parameters so the order can be
/// tested without a database or a session.
///
/// [prepare] returns the number of unsent changes after a sync attempt. When there are some, [confirm]
/// decides whether to go on; "no" leaves everything as it was. [wipe] and [signOut] run in this order,
/// and a failed wipe ends the flow before the user is signed out.
Future<void> manualSignOut({
  required Future<int> Function() prepare,
  required Future<bool> Function(int unsent) confirm,
  required Future<void> Function() wipe,
  required Future<void> Function() signOut,
}) async {
  final unsent = await prepare();
  if (unsent > 0 && !await confirm(unsent)) return;
  await wipe();
  await signOut();
}
