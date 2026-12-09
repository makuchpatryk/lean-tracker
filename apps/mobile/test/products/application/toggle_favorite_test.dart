import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/products/application/product_ports.dart';
import 'package:lean_tracker/products/application/toggle_favorite.dart';

import '../../support/fakes.dart';
import '../product_fakes.dart';

void main() {
  late FakeFavoritesStore store;
  late FakeClock clock;
  late ToggleFavorite toggle;

  setUp(() {
    store = FakeFavoritesStore();
    clock = FakeClock(DateTime(2026, 12, 9, 10));
    toggle = ToggleFavorite(store, clock, FakeUuid());
  });

  test('marks a product that is not a favorite (FR-009)', () async {
    expect(await toggle(ownProduct()), FavoriteToggle.added);

    expect(store.favorites.map((p) => p.key), ['own:p1']);
  });

  test('a second toggle removes the mark', () async {
    await toggle(ownProduct());

    expect(await toggle(ownProduct()), FavoriteToggle.removed);

    expect(store.favorites, isEmpty);
  });

  test('marking again after removing works', () async {
    await toggle(ownProduct());
    await toggle(ownProduct());

    expect(await toggle(ownProduct()), FavoriteToggle.added);

    expect(store.favorites, hasLength(1));
  });

  test('the row id comes from Uuid and the time from Clock in UTC', () async {
    await toggle(ownProduct());

    expect(store.calls.single.id, 'id-1');
    expect(store.calls.single.now, clock.current.toUtc());
    expect(store.calls.single.now.isUtc, isTrue);
  });

  test('a store that does not save is notSaved', () async {
    store.failToggle = true;

    expect(await toggle(ownProduct()), FavoriteToggle.notSaved);
  });

  test('a store exception becomes notSaved, not a throw (AD5)', () async {
    store.throwOnToggle = true;

    expect(await toggle(ownProduct()), FavoriteToggle.notSaved);
  });
}
