import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/sync/infrastructure/decode_or_null.dart';

int _id(Map<String, Object?> json) => json['id'] as int;

void main() {
  test('returns the model of a JSON of the right shape', () {
    expect(decodeOrNull(_id, {'id': 1}), 1);
  });

  test('a value of the wrong type gives null', () {
    expect(decodeOrNull(_id, {'id': 'one'}), isNull);
  });

  test('a value that does not parse gives null', () {
    DateTime at(Map<String, Object?> json) =>
        DateTime.parse(json['at'] as String);

    expect(decodeOrNull(at, {'at': 'yesterday'}), isNull);
  });
}
