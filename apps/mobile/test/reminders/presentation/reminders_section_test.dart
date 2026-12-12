@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/reminders/reminders.dart';
import 'package:lean_tracker/ui/app_buttons.dart';
import 'package:lean_tracker/ui/theme.dart';

import '../support.dart';

Widget app(RemindersHarness h) => ProviderScope(
  overrides: [
    reminderStoreProvider.overrideWithValue(h.store),
    reminderSchedulerProvider.overrideWithValue(h.scheduler),
    reminderTextsProvider.overrideWithValue(h.texts),
    openNotificationSettingsProvider.overrideWithValue(() async {}),
  ],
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
    home: const Scaffold(
      body: SingleChildScrollView(child: RemindersSection()),
    ),
  ),
);

/// Opens the time picker, picks [hour]:00 and confirms.
Future<void> addAt(WidgetTester tester, int hour) async {
  await tester.tap(find.text('Add reminder'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('$hour').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a fourth reminder is blocked with the limit message (FR-012)', (
    tester,
  ) async {
    final h = RemindersHarness();
    for (final minutes in [8 * 60, 12 * 60, 19 * 60]) {
      await h.add(Reminder(minutes));
    }
    await tester.pumpWidget(app(h));
    await tester.pumpAndSettle();

    expect(find.text('Maximum 3 reminders.'), findsOneWidget);
    final button = tester.widget<SecondaryButton>(
      find.byType(SecondaryButton).last,
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('a time picked by the user is saved and listed', (tester) async {
    final h = RemindersHarness();
    await tester.pumpWidget(app(h));
    await tester.pumpAndSettle();

    await addAt(tester, 8);

    expect(h.store.items, [const Reminder(8 * 60)]);
    expect(find.text('8:00 AM'), findsOneWidget);
  });

  testWidgets(
    'a missing permission shows the notice with a button to the settings',
    (tester) async {
      final h = RemindersHarness()
        ..scheduler.current = NotificationPermission.denied;
      h.scheduler.afterRequest = NotificationPermission.denied;
      await tester.pumpWidget(app(h));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Notifications are off. Reminders will not show until you allow them.',
        ),
        findsOneWidget,
      );
      expect(find.text('Open notification settings'), findsOneWidget);
    },
  );

  testWidgets('a refused permission keeps the time and tells the user', (
    tester,
  ) async {
    final h = RemindersHarness()
      ..scheduler.current = NotificationPermission.denied
      ..scheduler.afterRequest = NotificationPermission.denied;
    await tester.pumpWidget(app(h));
    await tester.pumpAndSettle();

    await addAt(tester, 8);

    expect(h.store.items, [const Reminder(8 * 60)]);
    expect(h.scheduler.requests, 1);
  });
}
