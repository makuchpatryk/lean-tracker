import '../../kernel/clock.dart';
import '../../kernel/limits/limits.dart';
import '../domain/product.dart';
import 'merge_products.dart';
import 'product_ports.dart';

/// Result of [SearchProducts].
sealed class ProductSearch {
  const ProductSearch();
}

/// The query is shorter than 2 characters (FR-006): nothing was searched.
final class SearchTooShort extends ProductSearch {
  const SearchTooShort();
}

final class SearchResults extends ProductSearch {
  const SearchResults(
    this.products, {
    required this.onlineResultsMissing,
    this.offResultsMissing = false,
    this.onlinePending = false,
  });

  /// Local products first (favorites, recents, own), then the API's (own, shared, OFF) that are not
  /// local already, then cached Open Food Facts products when the API could not ask Open Food Facts. At
  /// most [Limits.searchResultLimit] (FR-006).
  final List<Product> products;

  /// True when the API could not be reached, so only local and cached products are listed (BR-014).
  final bool onlineResultsMissing;

  /// True when the API answered but could not ask Open Food Facts: the list holds own and shared products
  /// and what the device cached.
  final bool offResultsMissing;

  /// True while the API has not answered yet: the list holds what the device has, and the final result
  /// follows.
  final bool onlinePending;
}

/// Name search (BP-002, FR-006): local favorites, recents and own products first, then the API; every
/// Open Food Facts product the API returns is cached on the device. When the API or Open Food Facts does
/// not answer, the cache stands in for it (AD13). The device answers first: the stream emits what the
/// device has at once (with [SearchResults.onlinePending]) and the complete result when the API has
/// answered, so a slow network never hides the local products (app-flow §4).
class SearchProducts {
  const SearchProducts(this._local, this._api, this._cache, this._clock);

  final LocalProducts _local;
  final ProductsApi _api;
  final OffProductCache _cache;
  final Clock _clock;

  Stream<ProductSearch> call(String rawQuery) async* {
    var query = rawQuery.trim();
    if (query.runes.length < Limits.searchQueryMin) {
      yield const SearchTooShort();
      return;
    }
    if (query.runes.length > Limits.searchQueryMax) {
      query = String.fromCharCodes(query.runes.take(Limits.searchQueryMax));
    }

    final local = await _local.search(query);
    final cached = await _cache.search(query);
    yield SearchResults(
      _limited(mergeProducts(local, cached)),
      onlineResultsMissing: false,
      onlinePending: true,
    );
    yield switch (await _api.search(query)) {
      RemoteOk(:final value) => await _fromApi(local, cached, value),
      RemoteOffline() || RemoteFailed() => SearchResults(
        _limited(mergeProducts(local, cached)),
        onlineResultsMissing: true,
      ),
    };
  }

  Future<ProductSearch> _fromApi(
    List<Product> local,
    List<Product> cached,
    RemoteProducts remote,
  ) async {
    await _cache.saveAll(_offOf(remote.items), now: _clock.now().toUtc());
    final products = mergeProducts(local, remote.items);
    if (!remote.offUnavailable) {
      return SearchResults(_limited(products), onlineResultsMissing: false);
    }
    final seen = {for (final p in products) p.key};
    return SearchResults(
      _limited([
        ...products,
        for (final p in cached)
          if (seen.add(p.key)) p,
      ]),
      onlineResultsMissing: false,
      offResultsMissing: true,
    );
  }
}

/// At most [Limits.searchResultLimit] products, in the order of FR-006 (R4).
List<Product> _limited(List<Product> products) =>
    products.take(Limits.searchResultLimit).toList();

/// The Open Food Facts products among [products], the ones the device caches.
List<Product> _offOf(List<Product> products) => [
  for (final p in products)
    if (p.source == ProductSource.off) p,
];
