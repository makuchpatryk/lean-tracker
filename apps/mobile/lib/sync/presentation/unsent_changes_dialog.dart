import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Warns that signing out now deletes [count] changes that were not sent (FR-013). Returns true when the
/// user chooses to sign out anyway, false for "Cancel" or a dismissed dialog.
Future<bool> showUnsentChangesDialog(
  BuildContext context, {
  required int count,
}) async {
  final l10n = AppLocalizations.of(context);
  final proceed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.signOutUnsentTitle),
      content: Text(l10n.signOutUnsentMessage(count)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.signOutAnyway),
        ),
      ],
    ),
  );
  return proceed ?? false;
}
