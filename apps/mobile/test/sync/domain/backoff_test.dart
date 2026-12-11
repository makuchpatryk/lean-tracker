import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/sync/domain/backoff.dart';

void main() {
  test('the backoff doubles from 2 seconds', () {
    expect(
      [for (var i = 0; i < 4; i++) backoffDelay(i)],
      [
        const Duration(seconds: 2),
        const Duration(seconds: 4),
        const Duration(seconds: 8),
        const Duration(seconds: 16),
      ],
    );
  });

  test('the backoff stops growing at 20 seconds (FR-013)', () {
    expect(backoffDelay(4), const Duration(seconds: 20));
    expect(backoffDelay(5), const Duration(seconds: 20));
    expect(backoffDelay(100), const Duration(seconds: 20));
  });
}
