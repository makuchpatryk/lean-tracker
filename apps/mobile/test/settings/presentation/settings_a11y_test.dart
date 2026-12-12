@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/reminders/reminders.dart';
import 'package:lean_tracker/settings/settings.dart';
import 'package:lean_tracker/sync/sync.dart';

import '../../reminders/support.dart';
import '../../support/a11y_harness.dart';
import '../../support/fakes.dart';
import '../../sync/engine_harness.dart';

const _goals = Goals(kcal: 2000, protein: 150, fat: 70, carbs: 240);

Future<void> _pump(
  WidgetTester tester,
  A11yVariant v,
  Widget screen, {
  List<Override> overrides = const [],
}) async {
  useTallPhone(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        goalsRepositoryProvider.overrideWithValue(
          FakeGoalsRepository(initial: const GoalsFound(_goals)),
        ),
        ...overrides,
      ],
      child: a11yApp(v, screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  a11yScreenTests(
    'Goals (first run)',
    (tester, v) => _pump(tester, v, const GoalsScreen()),
  );
  a11yScreenTests(
    'Edit goals',
    (tester, v) => _pump(tester, v, EditGoalsScreen(onDone: () {})),
  );
  a11yScreenTests(
    'About',
    (tester, v) => _pump(tester, v, const AboutScreen()),
  );

  // The Settings screen with the sync and reminders blocks and the delete button that app/ plugs in.
  a11yScreenTests('Settings', (tester, v) async {
    final reminders = RemindersHarness();
    final sync = EngineHarness();
    addTearDown(sync.engine.dispose);
    await _pump(
      tester,
      v,
      SettingsScreen(
        onEditGoals: () {},
        onOpenAbout: () {},
        onSignOut: () {},
        onDeleteAccount: () {},
        syncSection: const SyncSettingsSection(),
        remindersSection: const RemindersSection(),
      ),
      overrides: [
        reminderStoreProvider.overrideWithValue(reminders.store),
        reminderSchedulerProvider.overrideWithValue(reminders.scheduler),
        reminderTextsProvider.overrideWithValue(reminders.texts),
        openNotificationSettingsProvider.overrideWithValue(() async {}),
        syncEngineProvider.overrideWithValue(sync.engine),
        syncStateStoreProvider.overrideWithValue(sync.store),
      ],
    );
  });
}
