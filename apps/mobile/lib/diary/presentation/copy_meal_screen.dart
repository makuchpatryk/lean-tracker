import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../kernel/local_date.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/screen_header.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/copy_meal.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import 'diary_format.dart';
import 'diary_providers.dart';
import 'meal_card.dart';

/// Copies one meal of a day to another meal and day (BP-004, UF-002). The target starts as the source
/// meal and day; the user picks a day and a meal, confirms the count and kcal, and the screen pops back
/// to the source meal on success. The Diary follows `watchDay`, so nothing needs refreshing.
class CopyMealScreen extends ConsumerStatefulWidget {
  const CopyMealScreen({required this.meal, required this.date, super.key});

  final Meal meal;
  final LocalDate date;

  @override
  ConsumerState<CopyMealScreen> createState() => _CopyMealScreenState();
}

class _CopyMealScreenState extends ConsumerState<CopyMealScreen> {
  late Meal _targetMeal = widget.meal;
  late LocalDate _targetDate = widget.date;
  bool _busy = false;

  /// The user's meals in Diary order; empty until they are loaded.
  List<UserMeal> get _meals => ref.watch(mealsProvider).value ?? const [];

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate.toDateTime(),
      // Any past or future day may be a target (PRD D-16).
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _targetDate = LocalDate.of(picked));
    }
  }

  Future<void> _copy(int count, double kcal) async {
    final l10n = AppLocalizations.of(context);
    final format = DiaryFormat(l10n);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          l10n.copyConfirmTitle(format.mealName(_targetMeal, _meals)),
        ),
        content: Text(
          l10n.copyConfirmBody(
            count,
            format.whole(kcal),
            format.mealName(_targetMeal, _meals),
            _dateText(l10n, _targetDate),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.copyMeal),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final result = await ref.read(copyMealProvider)(
      fromDate: widget.date,
      fromMeal: widget.meal,
      toDate: _targetDate,
      toMeal: _targetMeal,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case CopyDone():
        Navigator.of(context).pop();
      case CopyEmpty():
        _say(l10n.errorCopyEmpty);
      case CopyNotSaved():
        _say(l10n.errorCopyNotSaved);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String _dateText(AppLocalizations l10n, LocalDate date) =>
      DateFormat.yMMMMd(l10n.localeName).format(date.toDateTime());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final format = DiaryFormat(l10n);
    final day = ref.watch(dayProvider(widget.date));
    final entries = day.value?.entriesByMeal[widget.meal] ?? const [];
    final kcal =
        day.value?.totals.perMeal[widget.meal]?.kcal ?? Nutrition.zero.kcal;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            ScreenHeader(title: l10n.copyMealTitle),
            const SizedBox(height: 12),
            Text(
              l10n.copySource(
                format.mealName(widget.meal, _meals),
                _dateText(l10n, widget.date),
              ),
              style: nunito(15, AppWeights.semiBold, color: palette.muted),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.copyTargetMealLabel,
              style: nunito(13, AppWeights.regular, color: palette.muted),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (index, userMeal) in _meals.indexed)
                  ChoiceChip(
                    label: Text(format.mealName(userMeal.meal, _meals)),
                    selected: _targetMeal == userMeal.meal,
                    selectedColor: mealColor(palette, index),
                    onSelected: (_) =>
                        setState(() => _targetMeal = userMeal.meal),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.copyTargetDateLabel,
              style: nunito(13, AppWeights.regular, color: palette.muted),
            ),
            const SizedBox(height: 4),
            SecondaryButton(
              label: _dateText(l10n, _targetDate),
              onPressed: _busy ? null : _pickDate,
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: l10n.copyEntriesButton(entries.length),
              // Disabled while loading, for an empty meal (BP-004) and while a copy is being saved.
              onPressed: entries.isEmpty || _busy
                  ? null
                  : () => _copy(entries.length, kcal),
            ),
          ],
        ),
      ),
    );
  }
}
