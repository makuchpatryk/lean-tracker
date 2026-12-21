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
import 'barcode_scan_sheet.dart';
import 'barcode_view.dart';
import 'product_format.dart';
import 'product_providers.dart';

/// What the product form does when the user confirms.
enum ProductFormMode {
  /// Add food. With "save as a product" on (the default) it saves a new own product (FR-008) and
  /// [ProductFormScreen.onSaved] gets it; with it off nothing is stored (BR-008), the name is optional and
  /// [ProductFormScreen.onValues] gets the checked values.
  create,

  /// Change an own product; [ProductFormScreen.onSaved] gets it. The screen can also delete it.
  edit,

  /// Change the values of a diary entry that has no product (BR-008). Like [create], but "save as a
  /// product" starts off: off, [ProductFormScreen.onValues] gets the checked values and nothing is stored;
  /// on, the values are saved as a new own product and [ProductFormScreen.onSaved] gets it.
  entryValues,
}

/// The own-product form: name, brand, barcode (read with the camera only, shown as a barcode and cleared
/// with a button), unit, values per 100 and the share switch, which is off by default (FR-008, BR-009). The
/// serving size is not asked; an edit keeps the one the product has. [initialBarcode] pre-fills the barcode
/// after a scan that found nothing (BR-008).
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen.create({
    required void Function(Product product) this.onSaved,
    required void Function(ProductValues values) this.onValues,
    this.initialBarcode,
    super.key,
  }) : mode = ProductFormMode.create,
       product = null,
       initialValues = null,
       onDeleted = null;

  const ProductFormScreen.entryValues({
    required ProductValues this.initialValues,
    required void Function(ProductValues values) this.onValues,
    required void Function(Product product) this.onSaved,
    super.key,
  }) : mode = ProductFormMode.entryValues,
       product = null,
       initialBarcode = null,
       onDeleted = null;

  const ProductFormScreen.edit({
    required Product this.product,
    required void Function(Product product) this.onSaved,
    required VoidCallback this.onDeleted,
    super.key,
  }) : mode = ProductFormMode.edit,
       initialBarcode = null,
       initialValues = null,
       onValues = null;

  final ProductFormMode mode;
  final Product? product;

  /// The values an [ProductFormMode.entryValues] form starts with.
  final ProductValues? initialValues;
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
  late final TextEditingController _kcal;
  late final TextEditingController _protein;
  late final TextEditingController _fat;
  late final TextEditingController _carbs;
  late ProductUnit _unit;
  late bool _isShared;

  /// The digits of the barcode; empty when the product has none. Only the camera sets it.
  late String _barcode;

  /// The serving size the form was opened with. The form does not ask for it: it only carries it, so an
  /// edit keeps it.
  late final double? _servingSize =
      widget.product?.servingSize ?? widget.initialValues?.servingSize;

  /// Create and entry-values modes: on saves a product (name required), off keeps the values only (name
  /// optional). It starts on for a new item and off for an entry that already exists.
  bool _saveAsProduct = true;
  Map<ProductField, ProductError> _errors = const {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    // Numbers are formatted once the locale is known, in didChangeDependencies; see _filled.
    // An entry-values form fills the name in didChangeDependencies: its placeholder name is text.
    _name = TextEditingController(text: p?.name ?? '');
    _brand = TextEditingController(text: p?.brand ?? '');
    _barcode = p?.barcode ?? widget.initialBarcode ?? '';
    _kcal = TextEditingController();
    _protein = TextEditingController();
    _fat = TextEditingController();
    _carbs = TextEditingController();
    _unit = p?.unit ?? widget.initialValues?.unit ?? ProductUnit.g;
    _isShared = p?.isShared ?? false;
    _saveAsProduct = widget.mode == ProductFormMode.create;
  }

  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    final p = widget.product;
    final v = widget.initialValues;
    // Both carry the same numbers; take whichever this form was opened with.
    final kcal = p?.kcalPer100 ?? v?.kcalPer100;
    if (kcal == null) return;
    _filled = true;
    final l10n = AppLocalizations.of(context);
    final format = ProductFormat(l10n);
    _kcal.text = format.fieldText(kcal);
    _protein.text = format.fieldText(p?.proteinPer100 ?? v?.proteinPer100 ?? 0);
    _fat.text = format.fieldText(p?.fatPer100 ?? v?.fatPer100 ?? 0);
    _carbs.text = format.fieldText(p?.carbsPer100 ?? v?.carbsPer100 ?? 0);
    // An entry typed in without a name carries the placeholder: show an empty field instead.
    if (v != null && v.name != l10n.productUnnamed) _name.text = v.name;
  }

  @override
  void dispose() {
    for (final c in [_name, _brand, _kcal, _protein, _fat, _carbs]) {
      c.dispose();
    }
    super.dispose();
  }

  ProductDraft _draft({String? name}) => ProductDraft(
    name: name ?? _name.text,
    brand: _brand.text,
    barcode: _barcode,
    unit: _unit,
    kcal: _kcal.text,
    protein: _protein.text,
    fat: _fat.text,
    carbs: _carbs.text,
    servingSize: _servingSize?.toStringAsFixed(1) ?? '',
    isShared: _isShared,
  );

  Future<void> _submit() async {
    setState(() => _busy = true);
    switch (widget.mode) {
      case ProductFormMode.create || ProductFormMode.entryValues
          when !_saveAsProduct:
        setState(() => _busy = false);
        final unnamed = _name.text.trim().isEmpty;
        final name = unnamed
            ? AppLocalizations.of(context).productUnnamed
            : null;
        switch (validateDraft(_draft(name: name))) {
          case ProductInvalid(:final errors):
            setState(() => _errors = errors);
          case ProductValid(:final values):
            widget.onValues?.call(values);
        }
      case ProductFormMode.create || ProductFormMode.entryValues:
        _handle(await ref.read(createOwnProvider)(_draft()));
      case ProductFormMode.edit:
        final id = widget.product?.id;
        _handle(
          id == null ? null : await ref.read(editOwnProvider)(id, _draft()),
        );
    }
  }

  /// Reads a barcode with the camera; it replaces the one the form has.
  Future<void> _scanBarcode() async {
    final code = await showBarcodeScanSheet(context);
    if (code == null || !mounted) return;
    setState(() {
      _barcode = code;
      _errors = {..._errors}..remove(ProductField.barcode);
    });
  }

  void _clearBarcode() => setState(() {
    _barcode = '';
    _errors = {..._errors}..remove(ProductField.barcode);
  });

  /// The scanned barcode, with buttons to scan again and to remove it. While there is none, the brand field
  /// has the scan icon instead. The digits cannot be typed or edited.
  Widget _barcodeSection(AppLocalizations l10n, AppPalette palette) {
    final error = _error(l10n, ProductField.barcode);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.productBarcodeLabel,
            style: nunito(13, AppWeights.semiBold, color: palette.muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: BarcodeView(code: _barcode)),
              Column(
                children: [
                  IconButton(
                    onPressed: _scanBarcode,
                    tooltip: l10n.productRescanBarcode,
                    icon: Icon(
                      Icons.photo_camera_outlined,
                      color: palette.muted,
                    ),
                  ),
                  IconButton(
                    onPressed: _clearBarcode,
                    tooltip: l10n.productRemoveBarcode,
                    icon: Icon(Icons.close, color: palette.muted),
                  ),
                ],
              ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error,
              style: nunito(13, AppWeights.regular, color: palette.error),
            ),
          ],
        ],
      ),
    );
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
      ProductFormMode.entryValues => l10n.productFormValuesTitle,
    };
    final editing = widget.mode == ProductFormMode.edit;
    final valuesOnly = widget.mode == ProductFormMode.entryValues;
    // Saving a product: the name is required. Keeping the values only: it is optional.
    final saving = editing || _saveAsProduct;

    Widget field(
      String label,
      TextEditingController controller,
      ProductField which, {
      TextInputType? keyboardType,
      Widget? trailing,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppTextField(
        label: label,
        controller: controller,
        keyboardType: keyboardType,
        trailing: trailing,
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
            if (!editing) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  l10n.productSaveAsProduct,
                  style: nunito(15, AppWeights.semiBold, color: palette.ink),
                ),
                subtitle: Text(
                  l10n.productSaveAsProductHint,
                  style: nunito(13, AppWeights.regular, color: palette.muted),
                ),
                value: _saveAsProduct,
                onChanged: (value) => setState(() {
                  _saveAsProduct = value ?? true;
                  // A name error from the other setting no longer applies.
                  _errors = {..._errors}..remove(ProductField.name);
                }),
              ),
              const SizedBox(height: 12),
            ],
            field(
              saving ? l10n.productNameLabel : l10n.productNameOptionalLabel,
              _name,
              ProductField.name,
            ),
            if (saving) ...[
              field(
                l10n.productBrandLabel,
                _brand,
                ProductField.brand,
                trailing: _barcode.isEmpty
                    ? IconButton(
                        onPressed: _scanBarcode,
                        tooltip: l10n.productScanBarcode,
                        icon: Icon(Icons.barcode_reader, color: palette.muted),
                      )
                    : null,
              ),
              if (_barcode.isNotEmpty) _barcodeSection(l10n, palette),
            ],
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
            if (saving) ...[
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
              label: saving
                  ? l10n.productSave
                  : valuesOnly
                  ? l10n.save
                  : l10n.productContinue,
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
