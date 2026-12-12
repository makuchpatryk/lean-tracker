@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/settings/presentation/about_screen.dart';
import 'package:lean_tracker/settings/presentation/goals_providers.dart';
import 'package:lean_tracker/settings/presentation/settings_screen.dart';
import 'package:lean_tracker/ui/theme.dart';

import '../../support/fakes.dart';

Widget app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  theme: lightTheme(),
  darkTheme: darkTheme(),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: const [Locale('en'), Locale('pl')],
  home: home,
);

void main() {
  testWidgets('the information screen names Open Food Facts and the ODbL', (
    tester,
  ) async {
    await tester.pumpWidget(app(const AboutScreen()));

    expect(find.textContaining('Open Food Facts'), findsOneWidget);
    expect(find.textContaining('Open Database License (ODbL)'), findsOneWidget);
  });

  testWidgets('the Polish attribution is shown too', (tester) async {
    await tester.pumpWidget(
      app(const AboutScreen(), locale: const Locale('pl')),
    );

    expect(find.textContaining('Open Food Facts'), findsOneWidget);
    expect(find.textContaining('ODbL'), findsOneWidget);
  });

  testWidgets('Settings has a row that opens the information screen', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          goalsRepositoryProvider.overrideWithValue(FakeGoalsRepository()),
        ],
        child: app(
          SettingsScreen(
            onEditGoals: () {},
            onOpenAbout: () => opened++,
            onSignOut: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('About and data sources'));

    expect(opened, 1);
  });
}
