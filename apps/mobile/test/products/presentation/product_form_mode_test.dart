import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/l10n/app_localizations.dart';
import 'package:lean_tracker/products/presentation/product_form_screen.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  test('create saves a product by default and may skip it (BR-008)', () {
    const mode = ProductFormMode.create;

    expect(mode.savesByDefault, isTrue);
    expect(mode.canSkipSaving, isTrue);
    expect(mode.canDelete, isFalse);
    expect(mode.title(l10n), l10n.productFormNewTitle);
    expect(mode.keepValuesLabel(l10n), l10n.productContinue);
  });

  test('edit always saves and may delete (FR-008)', () {
    const mode = ProductFormMode.edit;

    expect(mode.savesByDefault, isTrue);
    expect(mode.canSkipSaving, isFalse);
    expect(mode.canDelete, isTrue);
    expect(mode.title(l10n), l10n.productFormEditTitle);
  });

  test('entry values keeps the values unless asked to save (BR-008)', () {
    const mode = ProductFormMode.entryValues;

    expect(mode.savesByDefault, isFalse);
    expect(mode.canSkipSaving, isTrue);
    expect(mode.canDelete, isFalse);
    expect(mode.title(l10n), l10n.productFormValuesTitle);
    expect(mode.keepValuesLabel(l10n), l10n.save);
  });
}
