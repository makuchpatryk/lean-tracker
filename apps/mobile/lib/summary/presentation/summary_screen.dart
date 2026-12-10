import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/week_summary.dart';
import '../domain/week_summary.dart';
import 'summary_providers.dart';
import 'week_chart.dart';

/// The Summary tab: kcal of the last 7 days as bars with the goal line and the average, then the average
/// macros next to their goals (UF-005, FR-011). Days without entries are zero bars and stay out of the
/// averages (BR-015); with no entries at all the averages show a dash.
class SummaryScreen extends ConsumerWidget {
  const SummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final summary = ref.watch(weekSummaryProvider);
    final availability = ref.watch(weekAvailabilityProvider);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.summaryTitle,
                style: nunito(22, AppWeights.semiBold, color: palette.ink),
              ),
            ),
            const SizedBox(height: 16),
            if (availability.isLoading && !availability.hasValue)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (availability.value == WeekHistoryStatus.offlineMissing)
              _WeekOffline(
                onRetry: () => ref.invalidate(weekAvailabilityProvider),
              )
            else
              ...summary.when(
                loading: () => const [
                  Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (_, _) => [
                  Text(
                    l10n.errorUnknown,
                    style: nunito(15, AppWeights.regular, color: palette.error),
                  ),
                ],
                data: (data) => _content(context, data),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, WeekSummary data) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final number = NumberFormat.decimalPattern(l10n.localeName);
    String whole(double value) => number.format(value.round());
    final average = data.average;

    DecoratedBox card(Widget child) => DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.line),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );

    final dayLabels = [
      for (final day in data.days)
        DateFormat.E(l10n.localeName).format(day.date.toDateTime()),
    ];
    final chartLabel = l10n.summaryChartLabel(
      number.format(data.goals.kcal),
      [
        for (final (index, day) in data.days.indexed)
          l10n.summaryChartDay(dayLabels[index], whole(day.kcal)),
      ].join(', '),
    );

    Widget macro(
      String label,
      double? value,
      int goal,
      Color tint,
      Color ink,
    ) => DecoratedBox(
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadii.input),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: nunito(14, AppWeights.bold, color: ink),
              ),
            ),
            Text(
              value == null
                  ? l10n.summaryNoAverage
                  : l10n.summaryMacroAverage(whole(value), number.format(goal)),
              style: nunito(14, AppWeights.bold, color: ink),
            ),
          ],
        ),
      ),
    );

    return [
      card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.summaryAverageLabel,
              style: nunito(13, AppWeights.regular, color: palette.muted),
            ),
            const SizedBox(height: 4),
            Semantics(
              container: true,
              label: average == null
                  ? l10n.summaryNoAverage
                  : '${whole(average.kcal)} ${l10n.unitKcal}',
              excludeSemantics: true,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 8,
                children: [
                  Text(
                    average == null
                        ? l10n.summaryNoAverage
                        : whole(average.kcal),
                    style: nunito(40, AppWeights.extraBold, color: palette.ink),
                  ),
                  if (average != null)
                    Text(
                      l10n.unitKcal,
                      style: nunito(
                        15,
                        AppWeights.semiBold,
                        color: palette.muted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              label: chartLabel,
              excludeSemantics: true,
              child: Column(
                children: [
                  WeekChart(
                    days: data.days,
                    goalKcal: data.goals.kcal,
                    barColor: palette.primary,
                    // The palette's brown: the same family as the fat accent.
                    overGoalColor: palette.fat,
                    lineColor: palette.muted,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final label in dayLabels)
                        Expanded(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: nunito(
                              12,
                              AppWeights.regular,
                              color: palette.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.summaryGoalLine(number.format(data.goals.kcal)),
              style: nunito(13, AppWeights.semiBold, color: palette.muted),
            ),
            Text(
              l10n.summaryOverGoalNote,
              style: nunito(13, AppWeights.regular, color: palette.muted),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Semantics(
        header: true,
        child: Text(
          l10n.summaryMacrosTitle,
          style: nunito(15, AppWeights.bold, color: palette.ink),
        ),
      ),
      const SizedBox(height: 8),
      macro(
        l10n.macroProtein,
        average?.protein,
        data.goals.protein,
        palette.proteinTint,
        palette.protein,
      ),
      const SizedBox(height: 8),
      macro(
        l10n.macroFat,
        average?.fat,
        data.goals.fat,
        palette.fatTint,
        palette.fat,
      ),
      const SizedBox(height: 8),
      macro(
        l10n.macroCarbs,
        average?.carbs,
        data.goals.carbs,
        palette.carbsTint,
        palette.carbs,
      ),
    ];
  }
}

/// Shown instead of the chart when part of the week is not on the device and could not be fetched
/// (FR-013). No partial sums.
class _WeekOffline extends StatelessWidget {
  const _WeekOffline({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.summaryWeekOffline,
              textAlign: TextAlign.center,
              style: nunito(16, AppWeights.regular, color: palette.ink),
            ),
          ),
          const SizedBox(height: AppSpacing.gap),
          TextButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
