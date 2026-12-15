import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/domain/barcode_bars.dart';

String modules(String code) =>
    barcodeBars(code)!.map((bar) => bar ? '1' : '0').join();

void main() {
  test('an EAN-13 code is 95 modules in the standard pattern', () {
    // 5 chooses the left sides A B B A A B; guards 101, 01010, 101.
    const expected =
        '101'
        '0001011' // 9, set A
        '0100111' // 0, set B
        '0110011' // 1, set B
        '0010011' // 2, set A
        '0111101' // 3, set A
        '0011101' // 4, set B
        '01010'
        '1100110' // 1
        '1101100' // 2
        '1000010' // 3
        '1011100' // 4
        '1001110' // 5
        '1000100' // 7, the check digit
        '101';
    expect(modules('5901234123457'), expected);
  });

  test('a UPC-A code is drawn as the EAN-13 with a leading zero', () {
    expect(barcodeBars('036000291452'), hasLength(95));
    expect(modules('036000291452'), modules('0036000291452'));
  });

  test('an EAN-8 code is 67 modules with set A on the left', () {
    const expected =
        '101'
        '0001011' // 9
        '0101111' // 6
        '0111101' // 3
        '0110111' // 8
        '01010'
        '1001110' // 5
        '1110010' // 0
        '1000100' // 7
        '1011100' // 4, the check digit
        '101';
    expect(modules('96385074'), expected);
  });

  test('a code with a wrong check digit has no bars', () {
    expect(barcodeBars('5901234123450'), isNull);
    expect(barcodeBars('036000291453'), isNull);
    expect(barcodeBars('96385075'), isNull);
  });

  test('a code of another length has no bars', () {
    expect(barcodeBars('1234567890'), isNull);
    expect(barcodeBars('12345678901'), isNull);
    expect(barcodeBars('1'), isNull);
    expect(barcodeBars(''), isNull);
  });

  test('a code with a character that is not a digit has no bars', () {
    expect(barcodeBars('59012341234A7'), isNull);
    expect(barcodeBars('5901234 123457'), isNull);
  });
}
