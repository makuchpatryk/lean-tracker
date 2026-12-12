@Tags(['widget'])
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/summary/application/week_summary.dart';
import 'package:lean_tracker/summary/domain/week_summary.dart';
import 'package:lean_tracker/summary/presentation/summary_providers.dart';
import 'package:lean_tracker/summary/presentation/summary_screen.dart';

import '../../support/a11y_harness.dart';
import '../../support/fakes.dart';

class _Entries implements WeekEntries {
  @override
  Stream<List<EntryIntake>> watch(LocalDate from, LocalDate to) =>
      Stream.value([
        for (var i = 0; i < 6; i++)
          EntryIntake(
            date: const LocalDate(2026, 12, 9).addDays(-i),
            kcal: 1500.0 + 150 * i,
            protein: 90,
            fat: 50,
            carbs: 200,
          ),
      ]);
}

void main() {
  a11yScreenTests('Week summary', (tester, v) async {
    useTallPhone(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weekEntriesProvider.overrideWithValue(_Entries()),
          summaryClockProvider.overrideWithValue(
            FakeClock(DateTime(2026, 12, 9, 12)),
          ),
          weekGoalsProvider.overrideWithValue(
            const WeekGoals(kcal: 2000, protein: 150, fat: 70, carbs: 240),
          ),
          weekHistoryProvider.overrideWithValue(FakeWeekHistory()),
        ],
        child: a11yApp(v, const SummaryScreen()),
      ),
    );
    await tester.pumpAndSettle();
  });
}
