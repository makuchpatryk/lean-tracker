import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/infrastructure/product_snapshot_codec.dart';

void main() {
  test('a stored object is sent as it is', () {
    expect(snapshotJson('{"name":"Skyr","kcal":63}'), {
      'name': 'Skyr',
      'kcal': 63,
    });
  });

  test('a stored value that is not an object is sent as an empty one', () {
    for (final stored in ['[1]', '"Skyr"', 'null', 'not json', '']) {
      expect(snapshotJson(stored), isEmpty, reason: stored);
    }
  });
}
