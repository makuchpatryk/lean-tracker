@Tags(['widget'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/sync/sync.dart';
import 'package:lean_tracker/ui/theme.dart';

import '../application/fakes.dart';
import '../engine_harness.dart';

Future<AppLocalizations> pumpSection(
  WidgetTester tester,
  EngineHarness harness,
) async {
  addTearDown(() => unawaited(harness.engine.dispose()));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        syncEngineProvider.overrideWithValue(harness.engine),
        syncStateStoreProvider.overrideWithValue(harness.store),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        theme: lightTheme(),
        darkTheme: darkTheme(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('pl')],
        home: const Scaffold(body: SyncSettingsSection()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byType(SyncSettingsSection)));
}

FilledButton button(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

void main() {
  testWidgets('says so when it has never synced', (tester) async {
    final l10n = await pumpSection(tester, EngineHarness());

    expect(find.text(l10n.syncNeverSynced), findsOneWidget);
  });

  testWidgets('says how many changes the server refused', (tester) async {
    final l10n = await pumpSection(
      tester,
      EngineHarness(
        state: const SyncState(initialPullDone: true, failedCount: 1),
      ),
    );

    expect(find.text(l10n.syncFailedChanges(1)), findsOneWidget);
  });

  group('the problem of the last cycle', () {
    Future<AppLocalizations> pumpAfterCycle(
      WidgetTester tester,
      void Function(FakeApi api) fail,
    ) async {
      final harness = EngineHarness();
      fail(harness.api);
      // The cycle runs in the test's fake clock: run it before the widget is built.
      await tester.runAsync(() => harness.engine.syncNow());
      return pumpSection(tester, harness);
    }

    testWidgets('offline', (tester) async {
      final l10n = await pumpAfterCycle(
        tester,
        (api) => api.onPull = (_, _) async => const ApiOffline(),
      );

      expect(find.text(l10n.syncProblemOffline), findsOneWidget);
    });

    testWidgets('failed', (tester) async {
      final l10n = await pumpAfterCycle(
        tester,
        (api) => api.onPull = (_, _) async => const ApiFailed(),
      );

      expect(find.text(l10n.syncProblemFailed), findsOneWidget);
    });

    testWidgets('session expired', (tester) async {
      final l10n = await pumpAfterCycle(
        tester,
        (api) => api.onPull = (_, _) async => const ApiUnauthorized(),
      );

      expect(find.text(l10n.syncProblemUnauthorized), findsOneWidget);
    });
  });

  testWidgets('while a cycle runs the button is off and a tap adds no pull', (
    tester,
  ) async {
    final harness = EngineHarness();
    final release = Completer<void>();
    harness.entries.edit('e1', DateTime.utc(2026, 12, 10, 9));
    harness.api.onPush = (_) async {
      await release.future;
      return const ApiOk(PushResponse(rejected: [], versions: {}));
    };
    final l10n = await pumpSection(tester, harness);
    unawaited(harness.engine.syncNow());
    await tester.pump();
    await tester.pump();

    expect(find.text(l10n.syncInProgress), findsOneWidget);
    expect(button(tester).onPressed, isNull);
    final pulls = harness.api.pulls.length;
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump();
    expect(harness.api.pulls.length, pulls);

    release.complete();
    await tester.pumpAndSettle();
    expect(find.text(l10n.syncNow), findsOneWidget);
  });
}
