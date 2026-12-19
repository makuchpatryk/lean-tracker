import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../kernel/local_date.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/app_text_field.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/add_entry.dart';
import '../application/delete_entry.dart';
import '../application/edit_entry.dart';
import '../domain/meal.dart';
import '../domain/nutrition.dart';
import '../domain/product_snapshot.dart';
import '../domain/quantity.dart';
import '../domain/units.dart';
import 'diary_format.dart';
import 'diary_providers.dart';
import '../../ui/screen_header.dart';

/// Builds the star of the product of an entry, or null when it has none (an entry typed in by hand has
/// no key to favorite). The diary does not know the products module (AD3), so `app/` supplies the widget.
typedef FavoriteStarBuilder = Widget? Function(ProductSnapshot snapshot);

/// The quantity form (UF-003 step 3): quantity and unit with a live preview; changing an entry also shows
/// its meal and date, a new one has them from the screen it came from. One screen for a new entry
/// ([EntryFormScreen.create]) and for changing or deleting one ([EntryFormScreen.edit]).
/// A successful save or delete pops back, except that a new entry calls [onAdded] when it is given (the
/// app goes to the Diary). A new entry opens with [initialQuantity] and [initialUnit] when
/// they are given, the last use of a recent product (BP-003); a unit the product does not offer falls
/// back to its first unit (BR-006).
class EntryFormScreen extends ConsumerWidget {
  const EntryFormScreen.create({
    required ProductSnapshot this.snapshot,
    required Meal this.meal,
    required LocalDate this.date,
    this.initialQuantity,
    this.initialUnit,
    this.favoriteStar,
    this.onAdded,
    super.key,
  }) : entryId = null,
       onEditProduct = null,
       onEditValues = null,
       productDeleted = null,
       ownProductExists = null;

  const EntryFormScreen.edit({
    required String this.entryId,
    this.favoriteStar,
    this.onEditProduct,
    this.onEditValues,
    this.productDeleted,
    this.ownProductExists,
    super.key,
  }) : onAdded = null,
       snapshot = null,
       meal = null,
       date = null,
       initialQuantity = null,
       initialUnit = null;

  final String? entryId;
  final ProductSnapshot? snapshot;
  final Meal? meal;
  final LocalDate? date;
  final double? initialQuantity;
  final EntryUnit? initialUnit;
  final FavoriteStarBuilder? favoriteStar;

  /// Called after a new entry is saved, instead of going back one screen.
  final VoidCallback? onAdded;

  /// Opens the editor of the own product with this id and returns the snapshot of the product as it was
  /// saved, or null when the user left without saving. The entry takes those values when it is saved. The
  /// button shows only on an entry of an own product.
  final Future<ProductSnapshot?> Function(String productId)? onEditProduct;

  /// Opens the form that changes the values of an entry typed in by hand and returns the new snapshot, or
  /// null when the user leaves without saving. The button shows only on such an entry.
  final Future<ProductSnapshot?> Function(ProductSnapshot current)?
  onEditValues;

  /// Whether this device holds the user's own product with this id as deleted. Such an entry is turned
  /// into an entry typed in by hand when it is opened, so its values can be changed (BR-007). A product
  /// this device does not hold (another user's shared product) is not deleted: the entry is left alone.
  final Future<bool> Function(String productId)? productDeleted;

  /// Whether the user's own live product with this id exists. Only then the entry offers to edit the
  /// product; a shared product of someone else cannot be edited here (FR-008).
  final Future<bool> Function(String productId)? ownProductExists;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = entryId;
    if (id == null) {
      final product = snapshot;
      final initialMeal = meal;
      final initialDate = date;
      if (product == null || initialMeal == null || initialDate == null) {
        return const _FormMessage(unknown: true);
      }
      final units = unitsFor(product);
      final quantity = initialQuantity;
      final unit = initialUnit;
      return _EntryForm(
        snapshot: product,
        meal: initialMeal,
        date: initialDate,
        unit: unit != null && units.contains(unit) ? unit : units.first,
        quantityText: quantity == null
            ? '100'
            : DiaryFormat(AppLocalizations.of(context)).fieldText(quantity),
        favoriteStar: favoriteStar,
        onAdded: onAdded,
      );
    }

    final format = DiaryFormat(AppLocalizations.of(context));
    return ref
        .watch(entryProvider(id))
        .when(
          loading: () => const _FormMessage(),
          error: (_, _) => const _FormMessage(unknown: true),
          data: (entry) => entry == null
              ? const _FormMessage(unknown: true)
              : _EntryForm(
                  entryId: entry.id,
                  snapshot: entry.snapshot,
                  meal: entry.meal,
                  date: entry.entryDate,
                  unit: entry.unit,
                  quantityText: format.fieldText(entry.quantity),
                  favoriteStar: favoriteStar,
                  onEditProduct: onEditProduct,
                  onEditValues: onEditValues,
                  productDeleted: productDeleted,
                  ownProductExists: ownProductExists,
                ),
        );
  }
}

/// A form with nothing to edit: still loading, or the entry is gone.
class _FormMessage extends StatelessWidget {
  const _FormMessage({this.unknown = false});

  final bool unknown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(title: l10n.quantityTitle),
              const SizedBox(height: 16),
              if (unknown)
                Text(
                  l10n.errorUnknown,
                  style: nunito(15, AppWeights.regular, color: palette.error),
                )
              else
                const Center(child: CircularProgressIndicator()),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryForm extends ConsumerStatefulWidget {
  const _EntryForm({
    required this.snapshot,
    required this.meal,
    required this.date,
    required this.unit,
    required this.quantityText,
    this.favoriteStar,
    this.onAdded,
    this.onEditProduct,
    this.onEditValues,
    this.productDeleted,
    this.ownProductExists,
    this.entryId,
  });

  /// Null for a new entry.
  final String? entryId;
  final ProductSnapshot snapshot;
  final Meal meal;
  final LocalDate date;
  final EntryUnit unit;
  final String quantityText;
  final FavoriteStarBuilder? favoriteStar;
  final VoidCallback? onAdded;
  final Future<ProductSnapshot?> Function(String productId)? onEditProduct;
  final Future<ProductSnapshot?> Function(ProductSnapshot current)?
  onEditValues;
  final Future<bool> Function(String productId)? productDeleted;
  final Future<bool> Function(String productId)? ownProductExists;

  @override
  ConsumerState<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<_EntryForm> {
  late final TextEditingController _quantity = TextEditingController(
    text: widget.quantityText,
  );
  late EntryUnit _unit = widget.unit;

  /// The values the entry is saved with: changed only by [_editValues], on an entry typed in by hand.
  late ProductSnapshot _snapshot = widget.snapshot;
  late final Meal _meal = widget.meal;
  late final LocalDate _date = widget.date;
  bool _busy = false;

  /// False once it is known that the product of this entry is not one the user can edit.
  bool _productEditable = true;

  bool get _editing => widget.entryId != null;

  @override
  void initState() {
    super.initState();
    unawaited(_letGoOfMissingProduct());
  }

  /// An entry of an own product that was deleted (here or on another phone) is no longer tied to anything:
  /// it becomes an entry typed in by hand, with the same name and values, and can be edited as one. A
  /// product that is simply not the user's (someone else's shared product) leaves the entry as it is.
  Future<void> _letGoOfMissingProduct() async {
    final productId = widget.snapshot.sourceRef;
    if (!_editing ||
        widget.snapshot.source != EntrySource.own ||
        productId == null) {
      return;
    }
    final deleted = widget.productDeleted;
    if (deleted != null && await deleted(productId)) {
      await ref.read(detachProductProvider)(productId);
      if (!mounted) return;
      setState(() {
        final s = _snapshot;
        _snapshot = ProductSnapshot(
          name: s.name,
          baseUnit: s.baseUnit,
          kcalPer100: s.kcalPer100,
          proteinPer100: s.proteinPer100,
          fatPer100: s.fatPer100,
          carbsPer100: s.carbsPer100,
          servingSize: s.servingSize,
          source: EntrySource.manual,
        );
      });
      return;
    }
    final exists = widget.ownProductExists;
    if (exists != null && !await exists(productId)) {
      if (!mounted) return;
      setState(() => _productEditable = false);
    }
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  double? get _validQuantity => switch (parseQuantity(_quantity.text)) {
    ValidQuantity(:final value) => value,
    InvalidQuantity() => null,
  };

  void _step(int direction) {
    final next = stepQuantity(_validQuantity ?? 0, _unit, direction);
    final format = DiaryFormat(AppLocalizations.of(context));
    setState(() => _quantity.text = format.fieldText(next));
  }

  Future<void> _save() async {
    final id = widget.entryId;
    setState(() => _busy = true);
    final saved = id == null
        ? switch (await ref.read(addEntryProvider)(
            snapshot: _snapshot,
            quantityText: _quantity.text,
            unit: _unit,
            meal: _meal,
            date: _date,
          )) {
            EntryAdded() => true,
            QuantityRejected() || UnitRejected() || EntryNotSaved() => false,
          }
        : switch (await ref.read(editEntryProvider)(
            id: id,
            quantityText: _quantity.text,
            unit: _unit,
            meal: _meal,
            date: _date,
            snapshot: _snapshot == widget.snapshot ? null : _snapshot,
          )) {
            EntryEdited() => true,
            EditQuantityRejected() ||
            EditUnitRejected() ||
            EditSnapshotRejected() ||
            EditEntryNotFound() ||
            EditNotSaved() => false,
          };
    _finish(saved);
  }

  Future<void> _delete() async {
    final id = widget.entryId;
    if (id == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteEntryQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final deleted = switch (await ref.read(deleteEntryProvider)(id)) {
      EntryDeleted() => true,
      DeleteEntryNotFound() || DeleteNotSaved() => false,
    };
    _finish(deleted);
  }

  /// Opens the editor of the product of this entry; the entry then shows the product's new values and
  /// keeps them when it is saved.
  Future<void> _editProduct(String productId) async {
    final edit = widget.onEditProduct;
    if (edit == null) return;
    final changed = await edit(productId);
    if (changed == null || !mounted) return;
    _takeSnapshot(changed);
  }

  /// Opens the values form of an entry typed in by hand; the result is kept until Save.
  Future<void> _editValues() async {
    final edit = widget.onEditValues;
    if (edit == null) return;
    final changed = await edit(_snapshot);
    if (changed == null || !mounted) return;
    _takeSnapshot(changed);
  }

  void _takeSnapshot(ProductSnapshot changed) {
    setState(() {
      _snapshot = changed;
      // The unit may no longer fit, such as g after the values moved to ml.
      final units = unitsFor(changed);
      if (!units.contains(_unit)) _unit = units.first;
    });
  }

  /// Pops after a success; a failure keeps the form and says so (UF-002).
  void _finish(bool success) {
    if (!mounted) return;
    setState(() => _busy = false);
    if (success) {
      final onAdded = widget.onAdded;
      if (onAdded != null && !_editing) {
        onAdded();
      } else {
        Navigator.of(context).pop();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).errorEntryNotSaved),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final format = DiaryFormat(l10n);
    final snapshot = _snapshot;
    final quantity = _validQuantity;
    final nutrition = quantity == null
        ? Nutrition.zero
        : entryNutrition(snapshot, quantity, _unit);
    final dateText = DateFormat.yMMMMd(
      l10n.localeName,
    ).format(_date.toDateTime());

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            ScreenHeader(title: l10n.quantityTitle),
            const SizedBox(height: 12),
            // The meal and the date come from where the entry was added: shown for information only.
            if (_editing) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _InfoField(
                      label: l10n.mealLabel,
                      value: format.mealName(
                        _meal,
                        ref.watch(mealsProvider).value ?? const [],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _InfoField(label: l10n.dateLabel, value: dateText),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    snapshot.name,
                    style: nunito(20, AppWeights.extraBold, color: palette.ink),
                  ),
                ),
                ?widget.favoriteStar?.call(snapshot),
              ],
            ),
            Text(
              format.productInfo(snapshot),
              style: nunito(14, AppWeights.regular, color: palette.muted),
            ),
            const SizedBox(height: 16),
            _PreviewCard(nutrition: nutrition, format: format),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: () => _step(-1),
                  tooltip: l10n.a11yDecrease,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Expanded(
                  child: AppTextField(
                    label: l10n.quantityLabel,
                    controller: _quantity,
                    // The serving chip already names the unit; its long text would not fit beside the − and + buttons.
                    suffix: _unit == EntryUnit.serving
                        ? null
                        : format.unit(_unit, snapshot),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    errorText: quantity == null
                        ? l10n.errorQuantityRange
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                IconButton(
                  onPressed: () => _step(1),
                  tooltip: l10n.a11yIncrease,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final unit in unitsFor(snapshot))
                  ChoiceChip(
                    label: Text(format.unit(unit, snapshot)),
                    selected: _unit == unit,
                    onSelected: (_) => setState(() => _unit = unit),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: l10n.save,
              onPressed: quantity == null || _busy ? null : _save,
            ),
            if (_editing &&
                _productEditable &&
                snapshot.source == EntrySource.own &&
                snapshot.sourceRef != null &&
                widget.onEditProduct != null) ...[
              const SizedBox(height: 12),
              SecondaryButton(
                label: l10n.productsEditProduct,
                onPressed: _busy
                    ? null
                    : () => _editProduct(snapshot.sourceRef!),
              ),
            ],
            if (_editing &&
                snapshot.source == EntrySource.manual &&
                widget.onEditValues != null) ...[
              const SizedBox(height: 12),
              SecondaryButton(
                label: l10n.productEditValues,
                onPressed: _busy ? null : _editValues,
              ),
            ],
            if (_editing) ...[
              const SizedBox(height: 12),
              SecondaryButton(
                label: l10n.deleteEntry,
                onPressed: _busy ? null : _delete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A label above its value, for what the user cannot change here.
class _InfoField extends StatelessWidget {
  const _InfoField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      container: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: nunito(13, AppWeights.regular, color: palette.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: nunito(15, AppWeights.semiBold, color: palette.ink),
          ),
        ],
      ),
    );
  }
}

/// Live preview of the entry: kcal and the three macros, one decimal (DESIGN "6,2 g").
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.nutrition, required this.format});

  final Nutrition nutrition;
  final DiaryFormat format;

  @override
  Widget build(BuildContext context) {
    final l10n = format.l10n;
    final palette = context.palette;

    Widget macro(String label, double grams, Color tint, Color ink) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(AppRadii.input),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            '$label ${format.oneDecimal(grams)} ${l10n.unitGram}',
            style: nunito(13, AppWeights.bold, color: ink),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              format.kcal(nutrition.kcal),
              style: nunito(32, AppWeights.extraBold, color: palette.ink),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                macro(
                  l10n.macroProtein,
                  nutrition.protein,
                  palette.proteinTint,
                  palette.protein,
                ),
                macro(
                  l10n.macroFat,
                  nutrition.fat,
                  palette.fatTint,
                  palette.fat,
                ),
                macro(
                  l10n.macroCarbs,
                  nutrition.carbs,
                  palette.carbsTint,
                  palette.carbs,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
