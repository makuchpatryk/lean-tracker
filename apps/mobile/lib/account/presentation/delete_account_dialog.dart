import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../domain/account_result.dart';
import 'account_providers.dart';

/// Asks the user to confirm the permanent deletion, then to prove who they are again: the password, or a
/// button for the provider (FR-016). Returns [DeleteAccountResult.deleted] when the account is gone, or
/// null when the user closed the dialog. Every other result stays on the dialog with its message.
Future<DeleteAccountResult?> showDeleteAccountDialog(BuildContext context) =>
    showDialog<DeleteAccountResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DeleteAccountDialog(),
    );

enum _Step { confirm, reauth, busy }

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  _Step _step = _Step.confirm;
  ReauthKind? _kind;
  DeleteAccountResult? _problem;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() => _step = _Step.busy);
    final kind = await ref.read(deleteAccountProvider).reauthKind();
    if (!mounted) return;
    setState(() {
      _kind = kind;
      _step = _Step.reauth;
    });
  }

  Future<void> _finish(Future<DeleteAccountResult> Function() run) async {
    setState(() {
      _step = _Step.busy;
      _problem = null;
    });
    final result = await run();
    if (!mounted) return;
    if (result == DeleteAccountResult.deleted) {
      Navigator.of(context).pop(result);
      return;
    }
    setState(() {
      _step = _Step.reauth;
      _problem = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final useCase = ref.read(deleteAccountProvider);
    final busy = _step == _Step.busy;

    final content = switch (_step) {
      _Step.confirm => Text(l10n.accountDeleteWarning),
      _Step.busy => const Center(child: CircularProgressIndicator()),
      _Step.reauth => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.accountDeleteReauthHint),
          const SizedBox(height: AppSpacing.gap),
          if (_kind == ReauthKind.password || _kind == null)
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(labelText: l10n.accountPasswordLabel),
            )
          else
            TextButton(
              onPressed: () => _finish(() => useCase.withProvider(_kind!)),
              child: Text(
                _kind == ReauthKind.google
                    ? l10n.accountContinueGoogle
                    : l10n.accountContinueApple,
              ),
            ),
          if (_problem case final problem?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.gap),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _problemText(l10n, problem),
                  style: nunito(14, AppWeights.semiBold, color: palette.ink),
                ),
              ),
            ),
        ],
      ),
    };

    final actions = switch (_step) {
      _Step.confirm => [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _continue,
          style: TextButton.styleFrom(foregroundColor: palette.error),
          child: Text(l10n.accountDeleteConfirm),
        ),
      ],
      _Step.reauth => [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        if (_kind == ReauthKind.password || _kind == null)
          TextButton(
            onPressed: () =>
                _finish(() => useCase.withPassword(_password.text)),
            style: TextButton.styleFrom(foregroundColor: palette.error),
            child: Text(l10n.accountDeleteConfirm),
          ),
      ],
      _Step.busy => <Widget>[],
    };

    return AlertDialog(
      title: Text(l10n.accountDeleteTitle),
      content: AbsorbPointer(absorbing: busy, child: content),
      actions: actions,
    );
  }
}

String _problemText(AppLocalizations l10n, DeleteAccountResult problem) =>
    switch (problem) {
      DeleteAccountResult.wrongPassword => l10n.accountDeleteWrongPassword,
      DeleteAccountResult.wrongAccount => l10n.errorNotYourAccount,
      DeleteAccountResult.cancelled => l10n.accountDeleteCancelled,
      DeleteAccountResult.offline => l10n.accountDeleteOffline,
      DeleteAccountResult.failed => l10n.accountDeleteFailed,
      DeleteAccountResult.deleted => '',
    };
