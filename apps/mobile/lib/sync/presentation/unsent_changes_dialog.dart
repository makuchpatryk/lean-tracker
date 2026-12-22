import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/confirm_dialog.dart';

/// Warns that signing out now deletes [count] changes that were not sent (FR-013). Returns true when the
/// user chooses to sign out anyway, false for "Cancel" or a dismissed dialog.
Future<bool> showUnsentChangesDialog(
  BuildContext context, {
  required int count,
}) {
  final l10n = AppLocalizations.of(context);
  return confirmDialog(
    context,
    title: l10n.signOutUnsentTitle,
    body: l10n.signOutUnsentMessage(count),
    confirmLabel: l10n.signOutAnyway,
  );
}
