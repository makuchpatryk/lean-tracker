import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/application/record_recent.dart';
import 'package:lean_tracker/products/domain/product.dart';
import 'package:lean_tracker/products/domain/recent_product.dart';

import '../../support/fakes.dart';
import '../product_fakes.dart';

void main() {
  late FakeRecentsStore store;
  late FakeClock clock;
  late RecordRecent record;

  setUp(() {
    store = FakeRecentsStore();
    clock = FakeClock(DateTime(2026, 12, 9, 10));
    record = RecordRecent(store, clock);
  });

  test('stores the product with its quantity and unit, now in UTC', () async {
    final result = await record(
      ownProduct(),
      quantity: 150,
      unit: RecentUnit.serving,
    );

    expect(result, isA<RecentSaved>());
    final used = store.records.single;
    expect(used.product.key, 'own:p1');
    expect(used.quantity, 150);
    expect(used.unit, RecentUnit.serving);
    expect(used.now, clock.current.toUtc());
  });

  test('asks the store to keep at most 20 products (FR-009)', () async {
    await record(ownProduct(), quantity: 1, unit: RecentUnit.g);

    expect(store.records.single.limit, recentsLimit);
    expect(recentsLimit, 20);
  });

  test('the 21st product pushes the oldest out', () async {
    for (var i = 1; i <= 21; i++) {
      await record(ownProduct(id: 'p$i'), quantity: 1, unit: RecentUnit.g);
    }

    final keys = store.recents.map((r) => r.product.key).toList();
    expect(keys, hasLength(20));
    expect(keys.first, 'own:p21');
    expect(keys, isNot(contains('own:p1')));
  });

  test('a product used again moves to the front', () async {
    await record(ownProduct(id: 'a'), quantity: 1, unit: RecentUnit.g);
    await record(ownProduct(id: 'b'), quantity: 1, unit: RecentUnit.g);

    await record(ownProduct(id: 'a'), quantity: 5, unit: RecentUnit.g);

    expect(store.recents.map((r) => r.product.key), ['own:a', 'own:b']);
    expect(store.recents.first.quantity, 5);
  });

  test('a store that does not save is RecentNotSaved', () async {
    store.failRecord = true;

    final result = await record(ownProduct(), quantity: 1, unit: RecentUnit.g);

    expect(result, isA<RecentNotSaved>());
  });

  test('a store exception becomes RecentNotSaved, not a throw (Q3)', () async {
    store.throwOnRecord = true;

    final result = await record(ownProduct(), quantity: 1, unit: RecentUnit.g);

    expect(result, isA<RecentNotSaved>());
  });
}
