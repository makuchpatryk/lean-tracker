import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The UI text lives in `lib/l10n/*.arb` (code-quality.md: no literal user text in widgets). English is the
/// template and the fallback, Polish must say everything English says (FR-017).
Map<String, dynamic> _read(String name) =>
    jsonDecode(File('lib/l10n/$name.arb').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _keys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

void main() {
  final en = _read('app_en');
  final pl = _read('app_pl');

  test('every key exists in English and in Polish (FR-017)', () {
    expect(
      _keys(en).difference(_keys(pl)),
      isEmpty,
      reason: 'keys missing in app_pl.arb',
    );
    expect(
      _keys(pl).difference(_keys(en)),
      isEmpty,
      reason: 'keys missing in app_en.arb (the template)',
    );
  });

  test('no text is empty', () {
    for (final arb in [en, pl]) {
      for (final key in _keys(arb)) {
        expect(
          (arb[key] as String).trim(),
          isNotEmpty,
          reason: '$key is empty',
        );
      }
    }
  });

  test('both languages use every placeholder the template declares', () {
    for (final key in _keys(en)) {
      final meta = en['@$key'] as Map<String, dynamic>?;
      final placeholders =
          (meta?['placeholders'] as Map<String, dynamic>?)?.keys ??
          const <String>[];
      for (final name in placeholders) {
        expect(
          (en[key] as String).contains('{$name'),
          isTrue,
          reason: 'app_en.arb: $key does not use {$name}',
        );
        expect(
          (pl[key] as String).contains('{$name'),
          isTrue,
          reason: 'app_pl.arb: $key does not use {$name}',
        );
      }
    }
  });
}
