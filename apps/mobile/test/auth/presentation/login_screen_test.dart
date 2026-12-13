@Tags(['widget'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/app.dart';
import 'package:lean_tracker/auth/auth.dart';
import 'package:lean_tracker/reminders/reminders.dart';
import 'package:lean_tracker/settings/settings.dart';
import 'package:lean_tracker/sync/sync.dart';

import '../../reminders/support.dart';
import '../../support/fakes.dart';
import '../../sync/application/fakes.dart';

Future<FakeAuthGateway> pumpLogin(
  WidgetTester tester, {
  AuthResult result = const AuthOk(),
}) async {
  tester.view
    ..physicalSize = const Size(1080, 2400)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final gateway = FakeAuthGateway(result: result);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        reminderStoreProvider.overrideWithValue(FakeReminderStore()),
        reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
        reminderTextsProvider.overrideWithValue(FakeReminderTexts()),
        openNotificationSettingsProvider.overrideWithValue(() async {}),
        authGatewayProvider.overrideWithValue(gateway),
        goalsRepositoryProvider.overrideWithValue(FakeGoalsRepository()),
        syncEngineProvider.overrideWithValue(null),
        syncStateStoreProvider.overrideWithValue(FakeStateStore()),
      ],
      child: const LeanTrackerApp(),
    ),
  );
  await tester.pumpAndSettle();
  return gateway;
}

Future<void> submit(
  WidgetTester tester, {
  required String email,
  required String password,
  required String button,
}) async {
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.tap(find.widgetWithText(FilledButton, button));
  await tester.pumpAndSettle();
}

/// Opens the sign-up screen from the login screen and submits it.
Future<void> submitSignUp(
  WidgetTester tester, {
  required String email,
  required String password,
  required String repeat,
}) async {
  await tester.tap(find.widgetWithText(TextButton, 'Sign up'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.enterText(find.byType(TextField).at(2), repeat);
  await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the sign-up screen opens from login and goes back', (
    tester,
  ) async {
    await pumpLogin(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Sign up'));
    await tester.pumpAndSettle();
    expect(find.text('Repeat password'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Back to sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Repeat password'), findsNothing);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('a running sign-in shows a spinner on the button', (
    tester,
  ) async {
    final gateway = await pumpLogin(tester);
    gateway.signInGate = Completer<void>();
    await tester.enterText(find.byType(TextField).at(0), 'anna@example.com');
    await tester.enterText(find.byType(TextField).at(1), '12345678');

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);

    gateway.signInGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('"Back to sign in" on the check-email screen opens the login', (
    tester,
  ) async {
    final gateway = await pumpLogin(tester);
    gateway.emit(AuthStatus.awaitingConfirmation);
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Back to sign in'));
    await tester.pumpAndSettle();
    gateway.emit(
      AuthStatus.signedOut,
    ); // what the real gateway does after sign-out
    await tester.pumpAndSettle();

    expect(find.text('Check your email'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('a repeated password that differs shows its error', (
    tester,
  ) async {
    final gateway = await pumpLogin(tester);

    await submitSignUp(
      tester,
      email: 'anna@example.com',
      password: '12345678',
      repeat: '12345679',
    );

    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(gateway.calls, isEmpty);
  });

  testWidgets(
    'a 7-character password shows the length error and calls nothing (FR-001 criterion 2)',
    (tester) async {
      final gateway = await pumpLogin(tester);

      await submitSignUp(
        tester,
        email: 'anna@example.com',
        password: '1234567',
        repeat: '1234567',
      );

      expect(
        find.text('Password must have at least 8 characters.'),
        findsOneWidget,
      );
      expect(gateway.calls, isEmpty);
    },
  );

  testWidgets('an invalid email shows the email error', (tester) async {
    await pumpLogin(tester);

    await submit(
      tester,
      email: 'anna',
      password: '12345678',
      button: 'Sign in',
    );

    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('an already registered email shows its error (UF-001)', (
    tester,
  ) async {
    final gateway = await pumpLogin(
      tester,
      result: const AuthError(EmailAlreadyRegistered()),
    );

    await submitSignUp(
      tester,
      email: 'anna@example.com',
      password: '12345678',
      repeat: '12345678',
    );

    expect(find.text('This email is already registered.'), findsOneWidget);
    expect(gateway.calls, ['signUp']);
  });

  testWidgets('no network shows the connection error (UF-001)', (tester) async {
    await pumpLogin(tester, result: const AuthError(NoConnection()));

    await submit(
      tester,
      email: 'anna@example.com',
      password: '12345678',
      button: 'Sign in',
    );

    expect(find.text('No connection. Try again.'), findsOneWidget);
  });
}
