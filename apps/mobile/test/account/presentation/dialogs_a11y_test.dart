@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/account/account.dart';
import 'package:lean_tracker/sync/presentation/unsent_changes_dialog.dart';

import '../../support/a11y_harness.dart';

class _Reauth implements Reauthenticator {
  @override
  Future<ReauthKind?> kind() async => null;

  @override
  Future<ReauthOutcome> withPassword(String password) async => ReauthOutcome.ok;

  @override
  Future<ReauthOutcome> withProvider(ReauthKind kind) async => ReauthOutcome.ok;
}

class _Api implements AccountApi {
  @override
  Future<ServerDeleteOutcome> deleteAccount() async =>
      ServerDeleteOutcome.deleted;
}

class _Nothing implements LocalDataCleaner, LocalSession {
  @override
  Future<void> wipe() async {}

  @override
  Future<void> end() async {}
}

/// A page with one button that opens a dialog; the dialog is up when this returns.
Future<void> _pumpDialog(
  WidgetTester tester,
  A11yVariant v,
  void Function(BuildContext context) open,
) async {
  useTallPhone(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deleteAccountProvider.overrideWithValue(
          DeleteAccount(
            reauth: _Reauth(),
            api: _Api(),
            cleaner: _Nothing(),
            session: _Nothing(),
          ),
        ),
      ],
      child: a11yApp(
        v,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => open(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  a11yScreenTests(
    'Delete account dialog',
    (tester, v) => _pumpDialog(tester, v, showDeleteAccountDialog),
  );
  a11yScreenTests(
    'Unsent changes dialog',
    (tester, v) => _pumpDialog(
      tester,
      v,
      (context) => showUnsentChangesDialog(context, count: 3),
    ),
  );
}
