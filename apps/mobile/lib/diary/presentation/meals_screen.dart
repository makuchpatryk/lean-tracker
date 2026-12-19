import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../kernel/limits/limits.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/screen_header.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/manage_meals.dart';
import '../domain/meal.dart';
import '../domain/meal_list.dart';
import 'diary_format.dart';
import 'diary_providers.dart';
import 'meal_card.dart';

/// The user's list of meals (BR-005): rename any meal, add a custom one, change the order by dragging and
/// delete one, whose entries then move to a meal the user picks. At least one meal stays and at most ten
/// are allowed.
class MealsScreen extends ConsumerWidget {
  const MealsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final format = DiaryFormat(l10n);
    final meals = ref.watch(mealsProvider);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ScreenHeader(title: l10n.mealsTitle),
              const SizedBox(height: 8),
              Expanded(
                child: meals.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Text(
                    l10n.errorUnknown,
                    style: nunito(15, AppWeights.regular, color: palette.error),
                  ),
                  data: (list) => ReorderableListView(
                    buildDefaultDragHandles: false,
                    onReorderItem: (from, to) async {
                      final order = [for (final m in list) m.meal];
                      order.insert(to, order.removeAt(from));
                      final result = await ref.read(reorderMealsProvider)(
                        order,
                      );
                      if (context.mounted) _report(context, result);
                    },
                    children: [
                      for (final (index, m) in list.indexed)
                        _MealTile(
                          key: ValueKey(m.meal.id),
                          index: index,
                          name: format.mealName(m.meal, list),
                          canDelete: list.length > Limits.mealsMin,
                          onRename: () => _rename(context, ref, m, list),
                          onDelete: () => _delete(context, ref, m, list),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if ((meals.value?.length ?? 0) >= Limits.mealsMax)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    l10n.mealsLimit,
                    style: nunito(13, AppWeights.regular, color: palette.muted),
                  ),
                ),
              PrimaryButton(
                label: l10n.mealsAdd,
                onPressed: (meals.value?.length ?? 0) >= Limits.mealsMax
                    ? null
                    : () => _add(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = await _askName(context, title: null, initial: '');
    if (name == null || !context.mounted) return;
    final result = await ref.read(addMealProvider)(name);
    if (context.mounted) _report(context, result);
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    UserMeal meal,
    List<UserMeal> list,
  ) async {
    final current = DiaryFormat(
      AppLocalizations.of(context),
    ).mealName(meal.meal, list);
    final name = await _askName(context, title: current, initial: current);
    if (name == null || !context.mounted) return;
    final result = await ref.read(renameMealProvider)(meal.meal, name);
    if (context.mounted) _report(context, result);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    UserMeal meal,
    List<UserMeal> list,
  ) async {
    final target = await showDialog<Meal>(
      context: context,
      builder: (_) => _DeleteDialog(meal: meal, list: list),
    );
    if (target == null || !context.mounted) return;
    // The whole history is fetched first, which can take a moment on a new phone: say so.
    final navigator = Navigator.of(context, rootNavigator: true);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _FetchingHistoryDialog(),
      ),
    );
    final MealResult result;
    try {
      result = await ref.read(deleteMealProvider)(meal.meal, moveTo: target);
    } finally {
      navigator.pop();
    }
    if (context.mounted) _report(context, result);
  }

  /// Says so when a change did not go through; a name that is too long or short is shown in its dialog.
  void _report(BuildContext context, MealResult result) {
    if (result is MealDone) return;
    final l10n = AppLocalizations.of(context);
    final text = switch (result) {
      MealLimitReached() => l10n.mealsLimit,
      MealNameRejected() => l10n.mealNameError,
      MealHistoryUnavailable() => l10n.mealsHistoryUnavailable,
      MealDone() || MealRefused() || MealNotSaved() => l10n.mealsNotSaved,
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

/// A progress dialog without buttons, shown while the history is fetched for a deletion (R10).
class _FetchingHistoryDialog extends StatelessWidget {
  const _FetchingHistoryDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Expanded(child: Text(l10n.mealsFetchingHistory)),
        ],
      ),
    );
  }
}

/// A dialog with one text field for the name of a meal; null when the user cancels. [title] is null for a
/// new meal.
Future<String?> _askName(
  BuildContext context, {
  required String? title,
  required String initial,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(title: title, initial: initial),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});

  final String? title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final name = cleanMealName(_controller.text);
    if (name == null) {
      setState(() => _invalid = true);
    } else {
      Navigator.of(context).pop(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title == null ? l10n.mealsAdd : l10n.mealsRename),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: Limits.mealNameMax,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        onChanged: (_) {
          if (_invalid) setState(() => _invalid = false);
        },
        decoration: InputDecoration(
          labelText: l10n.mealNameLabel,
          errorText: _invalid ? l10n.mealNameError : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}

/// Asks where the entries of the meal go; pops the chosen meal, or null on cancel.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.meal, required this.list});

  final UserMeal meal;
  final List<UserMeal> list;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  late Meal _target = widget.list
      .firstWhere((m) => m.meal != widget.meal.meal)
      .meal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = DiaryFormat(l10n);
    final others = [
      for (final m in widget.list)
        if (m.meal != widget.meal.meal) m,
    ];
    return AlertDialog(
      title: Text(
        l10n.mealDeleteTitle(format.mealName(widget.meal.meal, widget.list)),
      ),
      content: RadioGroup<Meal>(
        groupValue: _target,
        onChanged: (value) => setState(() => _target = value ?? _target),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.mealDeleteMoveTo),
            for (final m in others)
              RadioListTile<Meal>(
                contentPadding: EdgeInsets.zero,
                value: m.meal,
                title: Text(format.mealName(m.meal, widget.list)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_target),
          child: Text(l10n.delete),
        ),
      ],
    );
  }
}

class _MealTile extends StatelessWidget {
  const _MealTile({
    required this.index,
    required this.name,
    required this.canDelete,
    required this.onRename,
    required this.onDelete,
    super.key,
  });

  final int index;
  final String name;
  final bool canDelete;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: mealColor(palette, index),
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.buttonHeight),
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(
                    Icons.drag_handle,
                    color: palette.ink,
                    semanticLabel: l10n.mealsReorder,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  name,
                  style: nunito(16, AppWeights.bold, color: palette.ink),
                ),
              ),
              IconButton(
                tooltip: l10n.mealsRename,
                onPressed: onRename,
                icon: Icon(Icons.edit_outlined, color: palette.ink),
              ),
              IconButton(
                tooltip: l10n.mealsDelete,
                onPressed: canDelete ? onDelete : null,
                icon: Icon(Icons.delete_outline, color: palette.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
