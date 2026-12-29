@Tags(['widget'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/app.dart';
import 'package:lean_tracker/app/summary_adapters.dart';
import 'package:lean_tracker/auth/auth.dart';
import 'package:lean_tracker/diary/diary.dart';
import 'package:lean_tracker/products/presentation/product_providers.dart';
import 'package:lean_tracker/reminders/reminders.dart';
import 'package:lean_tracker/settings/settings.dart';
import 'package:lean_tracker/summary/summary.dart';
import 'package:lean_tracker/sync/sync.dart';
import 'package:lean_tracker/ui/tokens.dart';

import '../support/fakes.dart';
import '../products/product_fakes.dart';
import '../reminders/support.dart';
import '../sync/engine_harness.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  FakeAuthGateway? gateway,
  FakeGoalsRepository? goals,
  SyncState syncState = const SyncState(initialPullDone: true),
  EngineHarness? sync,
  FakeClock? clock,
}) async {
  const dailyGoals = DailyGoals(kcal: 2200, protein: 150, fat: 70, carbs: 240);
  final entries = FakeEntryRepository();
  // Without a harness there is no running engine: the first pull counts as done unless a test says
  // otherwise. The sign-out steps always have fakes to run on.
  final harness = sync ?? EngineHarness(state: syncState);
  if (sync != null) {
    sync.engine.start();
    // Not awaited: cancelling the fake sources' streams needs the test's fake-async zone, which is gone in a tearDown.
    addTearDown(() => unawaited(sync.engine.dispose()));
  }
  tester.view
    ..physicalSize = const Size(1080, 2400)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        reminderStoreProvider.overrideWithValue(FakeReminderStore()),
        reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
        reminderTextsProvider.overrideWithValue(FakeReminderTexts()),
        openNotificationSettingsProvider.overrideWithValue(() async {}),
        authGatewayProvider.overrideWithValue(gateway ?? FakeAuthGateway()),
        goalsRepositoryProvider.overrideWithValue(
          goals ?? FakeGoalsRepository(),
        ),
        syncEngineProvider.overrideWithValue(sync?.engine),
        syncStateStoreProvider.overrideWithValue(harness.store),
        prepareSignOutProvider.overrideWithValue(
          PrepareSignOut(runner: harness.engine, sources: [harness.entries]),
        ),
        offProductCacheProvider.overrideWithValue(FakeOffProductCache()),
        wipeUserDataProvider.overrideWithValue(
          WipeUserData(sources: [harness.entries], state: harness.store),
        ),
        dayHistoryProvider.overrideWithValue(FakeDayHistory()),
        weekHistoryProvider.overrideWithValue(FakeWeekHistory()),
        entryRepositoryProvider.overrideWithValue(entries),
        mealRepositoryProvider.overrideWithValue(FakeMealRepository()),
        mealHistoryProvider.overrideWithValue(FakeMealHistory()),
        weekEntriesProvider.overrideWithValue(DiaryWeekEntries(entries)),
        weekGoalsProvider.overrideWithValue(weekGoalsOf(dailyGoals)),
        summaryClockProvider.overrideWithValue(FakeClock()),
        entryUsageRecorderProvider.overrideWithValue(FakeEntryUsageRecorder()),
        dailyGoalsProvider.overrideWithValue(dailyGoals),
        clockProvider.overrideWithValue(clock ?? FakeClock()),
        uuidProvider.overrideWithValue(FakeUuid()),
      ],
      child: const LeanTrackerApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a signed-out user sees the login screen (UF-001)', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Sign up'), findsOneWidget);
    expect(find.byTooltip('Continue with Google'), findsOneWidget);
    expect(find.byTooltip('Continue with Apple'), findsOneWidget);
  });

  testWidgets('a Polish system language shows Polish text (FR-017)', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('pl', 'PL')];

    await pumpApp(tester);

    expect(find.text('Zaloguj się'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets('another system language falls back to English (FR-017)', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];

    await pumpApp(tester);

    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('a light system theme uses the light theme (FR-017)', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;

    await pumpApp(tester);

    final theme = Theme.of(tester.element(find.byType(Scaffold).first));
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, AppPalette.light.background);
  });

  testWidgets('a dark system theme uses the dark theme (FR-017)', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

    await pumpApp(tester);

    final theme = Theme.of(tester.element(find.byType(Scaffold).first));
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, AppPalette.dark.background);
  });

  testWidgets(
    'a signed-in user without goals is held on the goals gate (BP-006)',
    (tester) async {
      await pumpApp(
        tester,
        gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
      );

      expect(find.text('Your daily goals'), findsOneWidget);
      expect(find.text('No entries'), findsNothing);
    },
  );

  testWidgets(
    'a signed-in user with goals lands on the Diary (FR-001 criterion 3)',
    (tester) async {
      await pumpApp(
        tester,
        gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
        goals: FakeGoalsRepository(
          initial: const GoalsFound(
            Goals(kcal: 2200, protein: 150, fat: 70, carbs: 240),
          ),
        ),
      );

      expect(find.text('No entries'), findsWidgets);
    },
  );

  testWidgets(
    'sign-up without a session shows the check-email screen (FR-001 criterion 1)',
    (tester) async {
      final gateway = FakeAuthGateway();
      await pumpApp(tester, gateway: gateway);

      gateway.emit(AuthStatus.awaitingConfirmation);
      await tester.pumpAndSettle();

      expect(find.text('Check your email'), findsOneWidget);
    },
  );

  testWidgets('a sign-in link that does not work says so on any screen', (
    tester,
  ) async {
    final gateway = FakeAuthGateway(initial: AuthStatus.awaitingConfirmation);
    await pumpApp(tester, gateway: gateway);

    gateway.emitLinkFailure(const UnknownAuthFailure());
    await tester.pump();
    await tester.pump();

    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);
  });

  testWidgets('the bottom bar has Diary, Summary and Settings (UF-005)', (
    tester,
  ) async {
    await pumpApp(
      tester,
      gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
      goals: FakeGoalsRepository(
        initial: const GoalsFound(
          Goals(kcal: 2200, protein: 150, fat: 70, carbs: 240),
        ),
      ),
    );

    Finder inBar(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    expect(inBar('Diary'), findsOneWidget);
    expect(inBar('Summary'), findsOneWidget);
    expect(inBar('Settings'), findsOneWidget);

    await tester.tap(inBar('Summary'));
    await tester.pumpAndSettle();

    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Average (days with entries)'), findsOneWidget);
  });

  syncTests();
}

void syncTests() {
  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();
  }

  const goals = GoalsFound(
    Goals(kcal: 2200, protein: 150, fat: 70, carbs: 240),
  );
  Finder badge() => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byType(Badge),
  );

  group('sync (FR-013)', () {
    testWidgets('nothing on the Settings tab when everything is sent', (
      tester,
    ) async {
      await pumpApp(
        tester,
        gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
        goals: FakeGoalsRepository(initial: goals),
        sync: EngineHarness(),
      );

      expect(badge(), findsNothing);
    });

    testWidgets('a dot on the Settings tab while changes wait to be sent', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = EngineHarness();
      harness.entries.edit('e1', DateTime.utc(2026, 12, 10, 9));
      harness.api.onPush = (_) async => const ApiOffline();

      await pumpApp(
        tester,
        gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
        goals: FakeGoalsRepository(initial: goals),
        sync: harness,
      );

      expect(badge(), findsOneWidget);
      expect(
        find.descendant(of: badge(), matching: find.text('!')),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel(RegExp('1 change not sent yet')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('an exclamation mark when the server refused changes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(
        tester,
        gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
        goals: FakeGoalsRepository(initial: goals),
        sync: EngineHarness(
          state: const SyncState(initialPullDone: true, failedCount: 2),
        ),
      );

      expect(
        find.descendant(of: badge(), matching: find.text('!')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('Sync problem')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets(
      'Settings shows the sync section with the last sync and Sync now',
      (tester) async {
        final harness = EngineHarness(
          state: SyncState(
            initialPullDone: true,
            lastSyncAt: DateTime.utc(2026, 12, 9, 18, 30),
          ),
        );
        await pumpApp(
          tester,
          gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
          goals: FakeGoalsRepository(initial: goals),
          sync: harness,
        );
        await openSettings(tester);
        final pulls = harness.api.pulls.length;

        expect(find.text('Synchronization'), findsOneWidget);
        expect(find.textContaining('Last sync:'), findsOneWidget);
        await tester.ensureVisible(find.text('Sync now'));
        await tester.tap(find.text('Sync now'));
        await tester.pumpAndSettle();

        expect(harness.api.pulls.length, pulls + 1);
      },
    );

    testWidgets('coming back after midnight shows the new day (BR-004)', (
      tester,
    ) async {
      final clock = FakeClock(DateTime(2026, 11, 25, 23, 50));
      await pumpApp(
        tester,
        gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
        goals: FakeGoalsRepository(initial: goals),
        clock: clock,
      );
      expect(find.text('Wednesday, November 25'), findsOneWidget);

      clock.current = DateTime(2026, 11, 26, 0, 10);
      // The framework only allows the real transitions, one step at a time.
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();

      expect(find.text('Thursday, November 26'), findsOneWidget);
    });

    testWidgets('coming back to the foreground runs a sync cycle', (
      tester,
    ) async {
      final harness = EngineHarness();
      await pumpApp(
        tester,
        gateway: FakeAuthGateway(initial: AuthStatus.signedIn),
        goals: FakeGoalsRepository(initial: goals),
        sync: harness,
      );
      final pulls = harness.api.pulls.length;

      // The framework only allows the real transitions: resumed - inactive - hidden - paused and back.
      Future<void> go(List<AppLifecycleState> states) async {
        for (final state in states) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
      }

      await go([
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      expect(harness.api.pulls.length, pulls);

      await go([
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      expect(harness.api.pulls.length, pulls + 1);
    });

    testWidgets(
      'signing out with nothing unsent wipes the data and ends the session',
      (tester) async {
        final gateway = FakeAuthGateway(initial: AuthStatus.signedIn);
        final harness = EngineHarness();
        await pumpApp(
          tester,
          gateway: gateway,
          goals: FakeGoalsRepository(initial: goals),
          sync: harness,
        );
        await openSettings(tester);

        await tester.ensureVisible(find.text('Sign out'));
        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();

        expect(find.text('Unsent changes'), findsNothing);
        expect(harness.entries.cleared, isTrue);
        expect(harness.store.cleared, isTrue);
        expect(gateway.calls, contains('signOut'));
      },
    );

    testWidgets(
      'signing out with unsent changes warns first; Cancel keeps everything',
      (tester) async {
        final gateway = FakeAuthGateway(initial: AuthStatus.signedIn);
        final harness = EngineHarness();
        harness.entries.edit('e1', DateTime.utc(2026, 12, 10, 9));
        harness.api.onPush = (_) async => const ApiOffline();
        await pumpApp(
          tester,
          gateway: gateway,
          goals: FakeGoalsRepository(initial: goals),
          sync: harness,
        );
        await openSettings(tester);

        await tester.ensureVisible(find.text('Sign out'));
        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'You have 1 unsent change. Signing out without sync will delete it.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(harness.entries.cleared, isFalse);
        expect(gateway.calls, isNot(contains('signOut')));
      },
    );

    testWidgets('"Sign out anyway" deletes the unsent changes and signs out', (
      tester,
    ) async {
      final gateway = FakeAuthGateway(initial: AuthStatus.signedIn);
      final harness = EngineHarness();
      harness.entries.edit('e1', DateTime.utc(2026, 12, 10, 9));
      harness.api.onPush = (_) async => const ApiOffline();
      await pumpApp(
        tester,
        gateway: gateway,
        goals: FakeGoalsRepository(initial: goals),
        sync: harness,
      );
      await openSettings(tester);

      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out anyway'));
      await tester.pumpAndSettle();

      expect(harness.entries.cleared, isTrue);
      expect(harness.entries.rows, isEmpty);
      expect(gateway.calls, contains('signOut'));
    });
  });
}
