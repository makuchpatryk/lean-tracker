import '../../kernel/clock.dart';
import '../../kernel/limits/limits.dart';
import '../domain/product.dart';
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
  });

  /// Local products first (favorites, recents, own), then the API's (own, shared, OFF) that are not
  /// local already, then cached Open Food Facts products when the API could not ask Open Food Facts.
  final List<Product> products;

  /// True when the API could not be reached, so only local and cached products are listed (BR-014).
  final bool onlineResultsMissing;

  /// True when the API answered but could not ask Open Food Facts: the list holds own and shared products
  /// and what the device cached.
  final bool offResultsMissing;
}

/// Name search (BP-002, FR-006): local favorites, recents and own products first, then the API; every
/// Open Food Facts product the API returns is cached on the device. When the API or Open Food Facts does
/// not answer, the cache stands in for it (AD13).
class SearchProducts {
  const SearchProducts(this._local, this._api, this._cache, this._clock);

  final LocalProducts _local;
  final ProductsApi _api;
  final OffProductCache _cache;
  final Clock _clock;

  Future<ProductSearch> call(String rawQuery) async {
    var query = rawQuery.trim();
    if (query.runes.length < Limits.searchQueryMin) {
      return const SearchTooShort();
    }
    if (query.runes.length > Limits.searchQueryMax) {
      query = String.fromCharCodes(query.runes.take(Limits.searchQueryMax));
    }

    final local = await _local.search(query);
    return switch (await _api.search(query)) {
      RemoteOk(:final value) => await _fromApi(query, local, value),
      RemoteOffline() || RemoteFailed() => await _fromDevice(query, local),
    };
  }

  Future<ProductSearch> _fromApi(
    String query,
    List<Product> local,
    RemoteProducts remote,
  ) async {
    await _cache.saveAll(_offOf(remote.items), now: _clock.now().toUtc());
    final fresh = {for (final p in remote.items) p.key: p};
    final listed = [for (final p in local) fresh[p.key] ?? p];
    final seen = {for (final p in listed) p.key};
    final products = [
      ...listed,
      for (final p in remote.items)
        if (seen.add(p.key)) p,
    ];
    if (!remote.offUnavailable) {
      return SearchResults(products, onlineResultsMissing: false);
    }
    final cached = await _cache.search(query);
    return SearchResults(
      [
        ...products,
        for (final p in cached)
          if (seen.add(p.key)) p,
      ],
      onlineResultsMissing: false,
      offResultsMissing: true,
    );
  }

  Future<ProductSearch> _fromDevice(String query, List<Product> local) async {
    final cached = await _cache.search(query);
    final fresh = {for (final p in cached) p.key: p};
    final listed = [for (final p in local) fresh[p.key] ?? p];
    final seen = {for (final p in listed) p.key};
    return SearchResults([
      ...listed,
      for (final p in cached)
        if (seen.add(p.key)) p,
    ], onlineResultsMissing: true);
  }
}

/// The Open Food Facts products among [products], the ones the device caches.
List<Product> _offOf(List<Product> products) => [
  for (final p in products)
    if (p.source == ProductSource.off) p,
];
