/// The bars of a product barcode: EAN-13 (13 digits), UPC-A (12) and EAN-8 (8), the shapes the scanner reads
/// (FR-005). Only a code with a correct check digit is drawn; the app stores digits only, so a code of any
/// other length or with a wrong check digit (for example UPC-E, which looks like EAN-8) has no bars.
library;

/// Left-hand digit patterns, set A ("L"); 1 is a bar module, 0 a space.
const _setA = [
  '0001101',
  '0011001',
  '0010011',
  '0111101',
  '0100011',
  '0110001',
  '0101111',
  '0111011',
  '0110111',
  '0001011',
];

/// Right-hand digit patterns: set A with bars and spaces swapped.
final _right = [for (final p in _setA) _swap(p)];

/// Set B ("G"), used for some left-hand digits of EAN-13: the right-hand pattern read backwards.
final _setB = [for (final p in _right) p.split('').reversed.join()];

/// Which left-hand set (A or B) the six digits after the first one use, chosen by the first digit.
const _parity = [
  'AAAAAA',
  'AABABB',
  'AABBAB',
  'AABBBA',
  'ABAABB',
  'ABBAAB',
  'ABBBAA',
  'ABABAB',
  'ABABBA',
  'ABBABA',
];

const _guard = '101';
const _centerGuard = '01010';

String _swap(String pattern) =>
    pattern.split('').map((m) => m == '1' ? '0' : '1').join();

/// True when the last digit of [digits] is the correct check digit for the rest (the same rule for
/// EAN-13, UPC-A and EAN-8: weights 3, 1, 3, ... from the digit next to the check digit).
bool _checkDigitMatches(List<int> digits) {
  var sum = 0;
  for (var i = digits.length - 2, weight = 3; i >= 0; i--) {
    sum += digits[i] * weight;
    weight = weight == 3 ? 1 : 3;
  }
  return (10 - sum % 10) % 10 == digits.last;
}

String _side(List<int> digits, String sets, List<List<String>> tables) => [
  for (var i = 0; i < digits.length; i++)
    tables[sets.codeUnitAt(i) - 'A'.codeUnitAt(0)][digits[i]],
].join();

/// The modules of [code] from left to right, `true` for a bar, or `null` when [code] cannot be drawn
/// (not 8, 12 or 13 digits, or a wrong check digit). EAN-13 is 95 modules, UPC-A the same (it is an EAN-13
/// with a leading 0), EAN-8 is 67.
List<bool>? barcodeBars(String code) {
  if (!RegExp(r'^\d+$').hasMatch(code)) return null;
  final digits = [for (final c in code.codeUnits) c - 0x30];
  if (digits.length != 8 && digits.length != 12 && digits.length != 13) {
    return null;
  }
  if (!_checkDigitMatches(digits)) return null;
  final tables = [_setA, _setB];
  final String pattern;
  if (digits.length == 8) {
    pattern =
        _guard +
        _side(digits.sublist(0, 4), 'AAAA', tables) +
        _centerGuard +
        _side(digits.sublist(4), 'AAAA', [_right, _right]) +
        _guard;
  } else {
    final ean13 = digits.length == 12 ? [0, ...digits] : digits;
    pattern =
        _guard +
        _side(ean13.sublist(1, 7), _parity[ean13.first], tables) +
        _centerGuard +
        _side(ean13.sublist(7), 'AAAAAA', [_right, _right]) +
        _guard;
  }
  return [for (final module in pattern.split('')) module == '1'];
}
