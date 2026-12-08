import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/app_text_field.dart';
import '../../ui/screen_header.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/own_products.dart';
import '../domain/product.dart';
import '../domain/product_values.dart';
import 'product_format.dart';
import 'product_providers.dart';

/// What the product form does when the user confirms.
enum ProductFormMode {
  /// Save a new own product (FR-008); [ProductFormScreen.onSaved] gets it.
  create,

  /// Change an own product; [ProductFormScreen.onSaved] gets it. The screen can also delete it.
  edit,

  /// Log food without a product (BR-008): nothing is stored, [ProductFormScreen.onValues] gets the
  /// checked values.
  entryOnly,
}

/// The own-product form: name, brand, barcode, unit, values per 100, serving size and the share switch,
/// which is off by default (FR-008, BR-009). [initialBarcode] pre-fills the barcode after a scan that
/// found nothing (BR-008).
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen.create({
    required void Function(Product product) this.onSaved,
    this.initialBarcode,
    super.key,
  }) : mode = ProductFormMode.create,
       product = null,
       onValues = null,
       onDeleted = null;

  const ProductFormScreen.edit({
    required Product this.product,
    required void Function(Product product) this.onSaved,
    required VoidCallback this.onDeleted,
    super.key,
  }) : mode = ProductFormMode.edit,
       initialBarcode = null,
       onValues = null;

  const ProductFormScreen.entryOnly({
    required void Function(ProductValues values) this.onValues,
    this.initialBarcode,
    super.key,
  }) : mode = ProductFormMode.entryOnly,
       product = null,
       onSaved = null,
       onDeleted = null;

  final ProductFormMode mode;
  final Product? product;
  final String? initialBarcode;
  final void Function(Product product)? onSaved;
  final void Function(ProductValues values)? onValues;
  final VoidCallback? onDeleted;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _brand;
  late final TextEditingController _barcode;
  late final TextEditingController _kcal;
  late final TextEditingController _protein;
  late final TextEditingController _fat;
  late final TextEditingController _carbs;
  late final TextEditingController _serving;
  late ProductUnit _unit;
  late bool _isShared;
  Map<ProductField, ProductError> _errors = const {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    // Numbers are formatted once the locale is known, in didChangeDependencies; see _filled.
    _name = TextEditingController(text: p?.name ?? '');
    _brand = TextEditingController(text: p?.brand ?? '');
    _barcode = TextEditingController(
      text: p?.barcode ?? widget.initialBarcode ?? '',
    );
    _kcal = TextEditingController();
    _protein = TextEditingController();
    _fat = TextEditingController();
    _carbs = TextEditingController();
    _serving = TextEditingController();
    _unit = p?.unit ?? ProductUnit.g;
    _isShared = p?.isShared ?? false;
  }

  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = widget.product;
    if (_filled || p == null) return;
    _filled = true;
    final format = ProductFormat(AppLocalizations.of(context));
    _kcal.text = format.fieldText(p.kcalPer100);
    _protein.text = format.fieldText(p.proteinPer100);
    _fat.text = format.fieldText(p.fatPer100);
    _carbs.text = format.fieldText(p.carbsPer100);
    final serving = p.servingSize;
    if (serving != null) _serving.text = format.fieldText(serving);
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _brand,
      _barcode,
      _kcal,
      _protein,
      _fat,
      _carbs,
      _serving,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  ProductDraft get _draft => ProductDraft(
    name: _name.text,
    brand: _brand.text,
    barcode: _barcode.text,
    unit: _unit,
    kcal: _kcal.text,
    protein: _protein.text,
    fat: _fat.text,
    carbs: _carbs.text,
    servingSize: _serving.text,
    isShared: _isShared,
  );

  Future<void> _submit() async {
    setState(() => _busy = true);
    switch (widget.mode) {
      case ProductFormMode.entryOnly:
        setState(() => _busy = false);
        switch (validateDraft(_draft)) {
          case ProductInvalid(:final errors):
            setState(() => _errors = errors);
          case ProductValid(:final values):
            widget.onValues?.call(values);
        }
      case ProductFormMode.create:
        _handle(await ref.read(createOwnProvider)(_draft));
      case ProductFormMode.edit:
        final id = widget.product?.id;
        _handle(
          id == null ? null : await ref.read(editOwnProvider)(id, _draft),
        );
    }
  }

  void _handle(OwnProductResult? result) {
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case OwnProductSaved(:final product):
        setState(() => _errors = const {});
        widget.onSaved?.call(product);
      case OwnProductInvalid(:final errors):
        setState(() => _errors = errors);
      case OwnProductNotSaved() || null:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).productNotSaved)),
        );
    }
  }

  Future<void> _delete() async {
    final id = widget.product?.id;
    if (id == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.productDeleteQuestion),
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
    final result = await ref.read(deleteOwnProvider)(id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == DeleteOwnResult.deleted) {
      widget.onDeleted?.call();
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.productNotSaved)));
    }
  }

  String? _error(AppLocalizations l10n, ProductField field) {
    final error = _errors[field];
    if (error == null) return null;
    if (error == ProductError.duplicateBarcode) {
      return l10n.productErrorDuplicateBarcode;
    }
    return switch (field) {
      ProductField.name => l10n.productErrorName,
      ProductField.brand => l10n.productErrorBrand,
      ProductField.barcode => l10n.productErrorBarcode,
      ProductField.kcal => l10n.productErrorKcal,
      ProductField.protein ||
      ProductField.fat ||
      ProductField.carbs => l10n.productErrorMacro,
      ProductField.servingSize => l10n.productErrorServing,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final number = const TextInputType.numberWithOptions(decimal: true);
    final title = switch (widget.mode) {
      ProductFormMode.create => l10n.productFormNewTitle,
      ProductFormMode.edit => l10n.productFormEditTitle,
      ProductFormMode.entryOnly => l10n.productFormManualTitle,
    };

    Widget field(
      String label,
      TextEditingController controller,
      ProductField which, {
      TextInputType? keyboardType,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppTextField(
        label: label,
        controller: controller,
        keyboardType: keyboardType,
        errorText: _error(l10n, which),
        onChanged: (_) => setState(() => _errors = {..._errors}..remove(which)),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            ScreenHeader(title: title),
            const SizedBox(height: 12),
            field(l10n.productNameLabel, _name, ProductField.name),
            field(l10n.productBrandLabel, _brand, ProductField.brand),
            field(
              l10n.productBarcodeLabel,
              _barcode,
              ProductField.barcode,
              keyboardType: TextInputType.number,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final unit in ProductUnit.values)
                  ChoiceChip(
                    label: Text(
                      unit == ProductUnit.g
                          ? l10n.productPer100g
                          : l10n.productPer100ml,
                    ),
                    selected: _unit == unit,
                    onSelected: (_) => setState(() => _unit = unit),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            field(
              l10n.productKcalLabel,
              _kcal,
              ProductField.kcal,
              keyboardType: number,
            ),
            field(
              l10n.productProteinLabel,
              _protein,
              ProductField.protein,
              keyboardType: number,
            ),
            field(
              l10n.productFatLabel,
              _fat,
              ProductField.fat,
              keyboardType: number,
            ),
            field(
              l10n.productCarbsLabel,
              _carbs,
              ProductField.carbs,
              keyboardType: number,
            ),
            field(
              l10n.productServingLabel,
              _serving,
              ProductField.servingSize,
              keyboardType: number,
            ),
            if (widget.mode != ProductFormMode.entryOnly) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l10n.productShare,
                  style: nunito(15, AppWeights.semiBold, color: palette.ink),
                ),
                subtitle: Text(
                  l10n.productShareHint,
                  style: nunito(13, AppWeights.regular, color: palette.muted),
                ),
                value: _isShared,
                onChanged: (value) => setState(() => _isShared = value),
              ),
              const SizedBox(height: 12),
            ],
            PrimaryButton(
              label: widget.mode == ProductFormMode.entryOnly
                  ? l10n.productContinue
                  : l10n.productSave,
              onPressed: _busy ? null : _submit,
            ),
            if (widget.mode == ProductFormMode.edit) ...[
              const SizedBox(height: 8),
              SecondaryButton(
                label: l10n.productDelete,
                onPressed: _busy ? null : _delete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The edit form for the own product [productId], loaded from the device. A product that is gone (or
/// not the user's) shows [ProductFormScreen]'s title and a message instead of a form.
class EditProductScreen extends ConsumerWidget {
  const EditProductScreen({
    required this.productId,
    required this.onSaved,
    required this.onDeleted,
    super.key,
  });

  final String productId;
  final void Function(Product product) onSaved;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    return ref
        .watch(ownProductProvider(productId))
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => _gone(l10n, palette),
          data: (product) => product == null
              ? _gone(l10n, palette)
              : ProductFormScreen.edit(
                  product: product,
                  onSaved: onSaved,
                  onDeleted: onDeleted,
                ),
        );
  }

  Widget _gone(AppLocalizations l10n, AppPalette palette) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ScreenHeader(title: l10n.productFormEditTitle),
            const SizedBox(height: 16),
            Text(
              l10n.errorUnknown,
              style: nunito(15, AppWeights.regular, color: palette.error),
            ),
          ],
        ),
      ),
    ),
  );
}
