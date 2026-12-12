@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/account/account.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/ui/theme.dart';

class _Reauth implements Reauthenticator {
  _Reauth({required this.reauthKind, this.outcome = ReauthOutcome.ok});

  final ReauthKind? reauthKind;
  final ReauthOutcome outcome;

  @override
  Future<ReauthKind?> kind() async => reauthKind;

  @override
  Future<ReauthOutcome> withPassword(String password) async => outcome;

  @override
  Future<ReauthOutcome> withProvider(ReauthKind kind) async => outcome;
}

class _Api implements AccountApi {
  int calls = 0;

  @override
  Future<ServerDeleteOutcome> deleteAccount() async {
    calls++;
    return ServerDeleteOutcome.deleted;
  }
}

class _Nothing implements LocalDataCleaner, LocalSession {
  @override
  Future<void> wipe() async {}

  @override
  Future<void> end() async {}
}

Widget host(DeleteAccount useCase) => ProviderScope(
  overrides: [deleteAccountProvider.overrideWithValue(useCase)],
  child: MaterialApp(
    theme: lightTheme(),
    darkTheme: darkTheme(),
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('pl')],
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => showDeleteAccountDialog(context),
          child: const Text('open'),
        ),
      ),
    ),
  ),
);

DeleteAccount useCase(Reauthenticator reauth, AccountApi api) => DeleteAccount(
  reauth: reauth,
  api: api,
  cleaner: _Nothing(),
  session: _Nothing(),
);

void main() {
  testWidgets(
    'the confirmation says the deletion is permanent, and nothing is deleted yet',
    (tester) async {
      final api = _Api();
      await tester.pumpWidget(
        host(useCase(_Reauth(reauthKind: ReauthKind.password), api)),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(api.calls, 0);
    },
  );

  testWidgets('a wrong password keeps the dialog open with the message', (
    tester,
  ) async {
    final api = _Api();
    await tester.pumpWidget(
      host(
        useCase(
          _Reauth(
            reauthKind: ReauthKind.password,
            outcome: ReauthOutcome.wrongPassword,
          ),
          api,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wrong');
    await tester.tap(find.text('Delete account').last);
    await tester.pumpAndSettle();

    expect(find.text('Wrong password.'), findsOneWidget);
    expect(api.calls, 0);
  });

  testWidgets(
    'an account with Google shows a Google button instead of a password field',
    (tester) async {
      await tester.pumpWidget(
        host(useCase(_Reauth(reauthKind: ReauthKind.google), _Api())),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete account').last);
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);
      expect(find.text('Continue with Google'), findsOneWidget);
    },
  );
}
