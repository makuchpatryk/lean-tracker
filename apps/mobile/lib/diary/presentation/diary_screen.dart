import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../kernel/local_date.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/day_history.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import 'day_summary_card.dart';
import 'diary_format.dart';
import 'diary_providers.dart';
import 'meal_card.dart';

/// The Diary: the selected day with its totals and four meal cards (UF-002, FR-003). `app/` supplies
/// the navigation, so the module never imports the router.
class DiaryScreen extends ConsumerWidget {
  const DiaryScreen({
    required this.onOpenMeal,
    required this.onAddEntry,
    super.key,
  });

  /// Opens the details of a meal on a date.
  final void Function(Meal meal, LocalDate date) onOpenMeal;

  /// Opens Add entry for a meal on a date.
  final void Function(Meal meal, LocalDate date) onAddEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final date = ref.watch(selectedDateProvider);
    final selected = ref.read(selectedDateProvider.notifier);
    final day = ref.watch(dayProvider(date));
    final availability = ref.watch(dayAvailabilityProvider(date));
    final offline = availability.value == DayHistoryStatus.offlineMissing;

    Future<void> pickDate() async {
      final picked = await showDatePicker(
        context: context,
        initialDate: date.toDateTime(),
        // Any past or future day may be logged (PRD D-16).
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (picked != null) selected.set(LocalDate.of(picked));
    }

    final dateText = toBeginningOfSentenceCase(
      DateFormat.MMMMEEEEd(l10n.localeName).format(date.toDateTime()),
      l10n.localeName,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: selected.previous,
                  tooltip: l10n.a11yPreviousDay,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      dateText,
                      textAlign: TextAlign.center,
                      style: nunito(
                        20,
                        AppWeights.extraBold,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: pickDate,
                  tooltip: l10n.a11yPickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                ),
                IconButton(
                  onPressed: selected.next,
                  tooltip: l10n.a11yNextDay,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (availability.isLoading && !availability.hasValue)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (offline)
              _DayOffline(
                onRetry: () => ref.invalidate(dayAvailabilityProvider(date)),
              )
            else
              ...day.when(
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
                data: (data) => [
                  DaySummaryCard(day: data),
                  for (final (index, userMeal) in data.meals.indexed) ...[
                    const SizedBox(height: 12),
                    MealCard(
                      meal: userMeal,
                      index: index,
                      name: DiaryFormat(
                        l10n,
                      ).mealName(userMeal.meal, data.meals),
                      entries: data.entriesByMeal[userMeal.meal] ?? const [],
                      total:
                          data.totals.perMeal[userMeal.meal] ?? Nutrition.zero,
                      onOpen: () => onOpenMeal(userMeal.meal, date),
                      onAdd: () => onAddEntry(userMeal.meal, date),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Shown instead of the rows and sums of a day that is not on the device and could not be fetched
/// (FR-013). No partial totals: a sum of the few entries that happen to be here would be wrong.
class _DayOffline extends StatelessWidget {
  const _DayOffline({required this.onRetry});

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
              l10n.diaryDayOffline,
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
