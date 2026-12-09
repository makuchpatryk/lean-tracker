@Tags(['widget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/summary/application/week_summary.dart';
import 'package:lean_tracker/summary/domain/week_summary.dart';
import 'package:lean_tracker/summary/presentation/summary_providers.dart';
import 'package:lean_tracker/summary/presentation/summary_screen.dart';
import 'package:lean_tracker/summary/presentation/week_chart.dart';
import 'package:lean_tracker/ui/theme.dart';

import '../../support/fakes.dart';

class _Entries implements WeekEntries {
  _Entries(this.entries);

  final List<EntryIntake> entries;

  @override
  Stream<List<EntryIntake>> watch(LocalDate from, LocalDate to) =>
      Stream.value(entries);
}

const _goals = WeekGoals(kcal: 2000, protein: 150, fat: 70, carbs: 240);

EntryIntake _intake(int daysAgo, double kcal, {double protein = 0}) =>
    EntryIntake(
      date: const LocalDate(2026, 12, 9).addDays(-daysAgo),
      kcal: kcal,
      protein: protein,
      fat: 0,
      carbs: 0,
    );

Future<void> _pump(
  WidgetTester tester,
  List<EntryIntake> entries, {
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = const Size(1080, 3000)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        weekEntriesProvider.overrideWithValue(_Entries(entries)),
        summaryClockProvider.overrideWithValue(
          FakeClock(DateTime(2026, 12, 9, 12)),
        ),
        weekGoalsProvider.overrideWithValue(_goals),
      ],
      child: MaterialApp(
        locale: locale,
        theme: lightTheme(),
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
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: const SummaryScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

WeekChartPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(WeekChart),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as WeekChartPainter;

void main() {
  testWidgets('shows the chart, the average label and the goal (UF-005)', (
    tester,
  ) async {
    await _pump(tester, [_intake(0, 2000), _intake(1, 1800), _intake(2, 2200)]);

    expect(find.byType(WeekChart), findsOneWidget);
    expect(find.text('Average (days with entries)'), findsOneWidget);
    expect(find.text('Goal 2,000 kcal'), findsOneWidget);
    expect(find.text('Brown bars are above the goal'), findsOneWidget);
    expect(_painter(tester).days, hasLength(7));
  });

  testWidgets('the average is over the days with entries only (FR-011)', (
    tester,
  ) async {
    await _pump(tester, [_intake(0, 2000), _intake(1, 1800), _intake(2, 2200)]);

    // 3 of 7 days: (2000 + 1800 + 2200) / 3 = 2000, not 6000 / 7.
    expect(find.text('2,000'), findsOneWidget);
    expect(_painter(tester).days.where((d) => !d.hasEntries), hasLength(4));
  });

  testWidgets('no entries: a dash for the average and the macros, zero bars', (
    tester,
  ) async {
    await _pump(tester, const []);

    expect(find.text('—'), findsNWidgets(4));
    expect(_painter(tester).days.every((d) => d.kcal == 0), isTrue);
  });

  testWidgets('the macro averages sit next to their goals', (tester) async {
    await _pump(tester, [
      _intake(0, 2000, protein: 120),
      _intake(1, 1000, protein: 80),
    ]);

    expect(find.text('100 / 150 g'), findsOneWidget);
    expect(find.text('Average macros per day'), findsOneWidget);
  });

  testWidgets('the chart has a screen reader label with every day', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, [_intake(0, 2400)]);

    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Calories per day, last 7 days\. Goal 2,000 kcal\. .*: 2,400 kcal$',
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('bars above the goal get the over-goal color', (tester) async {
    await _pump(tester, [_intake(0, 2400), _intake(1, 1500)]);

    final painter = _painter(tester);
    expect(painter.overGoalColor, isNot(painter.barColor));
    expect(painter.days.last.kcal > painter.goalKcal, isTrue);
  });

  testWidgets('works in Polish with large fonts at 360 dp', (tester) async {
    await _pump(
      tester,
      [_intake(0, 2000)],
      locale: const Locale('pl'),
      textScale: 2,
    );

    expect(find.text('Średnia (dni z wpisami)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('WeekChartPainter.scaleMax', () {
    DaySummary day(double kcal) => DaySummary(
      date: const LocalDate(2026, 12, 9),
      kcal: kcal,
      protein: 0,
      fat: 0,
      carbs: 0,
      hasEntries: kcal > 0,
    );

    test('is at least 1 kcal for an empty week with no goal', () {
      expect(WeekChartPainter.scaleMax([day(0)], 0), 1);
    });

    test('is the goal when every bar is lower', () {
      expect(WeekChartPainter.scaleMax([day(500)], 2000), 2000);
    });

    test('is the tallest bar when it passes the goal', () {
      expect(WeekChartPainter.scaleMax([day(500), day(2600)], 2000), 2600);
    });
  });
}
