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
  const SearchResults(this.products, {required this.onlineResultsMissing});

  /// Local products first (favorites, recents, own), then the API's (own, shared, OFF) that are not
  /// local already.
  final List<Product> products;

  /// True when the API could not be reached, so only local products are listed (BR-014).
  final bool onlineResultsMissing;
}

/// Name search (BP-002, FR-006): local favorites, recents and own products first, then the API;
/// offline, only the local ones.
class SearchProducts {
  const SearchProducts(this._local, this._api);

  final LocalProducts _local;
  final ProductsApi _api;

  Future<ProductSearch> call(String rawQuery) async {
    var query = rawQuery.trim();
    if (query.runes.length < Limits.searchQueryMin) {
      return const SearchTooShort();
    }
    if (query.runes.length > Limits.searchQueryMax) {
      query = String.fromCharCodes(query.runes.take(Limits.searchQueryMax));
    }

    final local = await _local.search(query);
    final remote = await _api.search(query);
    final seen = {for (final p in local) p.key};
    return switch (remote) {
      RemoteOk(:final value) => SearchResults([
        ...local,
        for (final p in value)
          if (seen.add(p.key)) p,
      ], onlineResultsMissing: false),
      RemoteOffline() ||
      RemoteFailed() => SearchResults(local, onlineResultsMissing: true),
    };
  }
}
