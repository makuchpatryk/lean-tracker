import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/rounding.dart';

void main() {
  test('rounds to one decimal place', () {
    expect(roundToOneDecimal(1.24), 1.2);
    expect(roundToOneDecimal(1.25), 1.3);
    expect(roundToOneDecimal(80), 80);
  });
}
