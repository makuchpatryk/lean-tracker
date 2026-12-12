import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/ui/theme.dart';

/// What a screen is pumped with in an accessibility run: the language and the text scale. The theme follows
/// the system brightness, which the harness sets (FR-017), so the pump needs `darkTheme` and the default
/// `themeMode` on its MaterialApp, like the real app.
class A11yVariant {
  const A11yVariant({required this.locale, required this.textScale});

  final Locale locale;
  final double textScale;
}

/// Pumps one screen for [variant]; the screen is fully built when it returns.
typedef A11yPump =
    Future<void> Function(WidgetTester tester, A11yVariant variant);

/// Text scale of the accessibility requirement: 200% (PRD section 16).
const a11yTextScale = 2.0;

/// A MaterialApp as the real one is set up (both themes, PL and EN) with the text scale of [variant]; for
/// screens whose own harness does not exist.
Widget a11yApp(A11yVariant variant, Widget home) {
  return MaterialApp(
    locale: variant.locale,
    theme: lightTheme(),
    darkTheme: darkTheme(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('pl')],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(variant.textScale)),
      child: child ?? const SizedBox.shrink(),
    ),
    home: home,
  );
}

/// Makes the view 360 x 1400 dp (a tall phone) until the test ends.
void useTallPhone(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(1080, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Registers one widget test per language (PL, EN) and theme (light, dark) for [screen], at 200% text:
/// no layout exception on a tall view and on a 360 x 640 dp phone, every tap target labelled and at least
/// 48 dp, text contrast of at least 4.5:1 (PRD section 16, FR-017).
void a11yScreenTests(String screen, A11yPump pump) {
  for (final locale in const [Locale('en'), Locale('pl')]) {
    for (final brightness in Brightness.values) {
      final label = '${locale.languageCode}, ${brightness.name}, 200% text';
      testWidgets('$screen is accessible ($label)', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        // The handle must be released inside the test body: the framework checks for it before tear-downs run.
        final semantics = tester.ensureSemantics();
        try {
          await pump(
            tester,
            A11yVariant(locale: locale, textScale: a11yTextScale),
          );
          expect(tester.takeException(), isNull, reason: 'layout, tall view');
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));

          // The same screen on a small phone: content must scroll instead of overflowing.
          tester.view.physicalSize = const Size(1080, 1920);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'layout, 360 x 640 dp',
          );
        } finally {
          semantics.dispose();
        }
      });
    }
  }
}
