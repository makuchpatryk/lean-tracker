import '../../kernel/clock.dart';
import '../domain/product.dart';
import 'product_ports.dart';

/// Result of [LookupBarcode].
sealed class BarcodeLookup {
  const BarcodeLookup();
}

/// One or more products have the barcode, in the order of FR-005: own, shared, Open Food Facts. The
/// user picks when there are several.
final class BarcodeFound extends BarcodeLookup {
  const BarcodeFound(this.candidates);

  final List<Product> candidates;
}

/// Nothing has the barcode: open the own-product form with it filled in (BR-008).
final class BarcodeNotFound extends BarcodeLookup {
  const BarcodeNotFound(this.barcode);

  final String barcode;
}

/// No network (or Open Food Facts did not answer) and the barcode is not stored on the device:
/// `OFFLINE_LOOKUP_UNAVAILABLE` (BR-014, FR-005). The user can search local products or add an own product.
final class OfflineLookupUnavailable extends BarcodeLookup {
  const OfflineLookupUnavailable(this.barcode);

  final String barcode;
}

/// Barcode lookup (BP-001, FR-005): the API first, so an Open Food Facts product is fresh and every one
/// found is cached; the device (own products, favorites, recents and the cache) completes the answer and
/// stands in for the API when it does not answer (AD13).
class LookupBarcode {
  const LookupBarcode(this._local, this._api, this._cache, this._clock);

  final LocalProducts _local;
  final ProductsApi _api;
  final OffProductCache _cache;
  final Clock _clock;

  Future<BarcodeLookup> call(String barcode) async {
    final local = await _local.byBarcode(barcode);
    switch (await _api.byBarcode(barcode)) {
      case RemoteOk(:final value):
        final off = [
          for (final p in value.items)
            if (p.source == ProductSource.off) p,
        ];
        await _cache.saveAll(off, now: _clock.now().toUtc());
        final candidates = _merge(local, value.items);
        if (value.offUnavailable) {
          return _withCache(barcode, candidates);
        }
        return candidates.isEmpty
            ? BarcodeNotFound(barcode)
            : BarcodeFound(candidates);
      case RemoteOffline() || RemoteFailed():
        return _withCache(barcode, local);
    }
  }

  /// [local] in its order with the values of the fresher product of the same key, then the products the
  /// API returned that are not in it.
  List<Product> _merge(List<Product> local, List<Product> remote) {
    final fresh = {for (final p in remote) p.key: p};
    final listed = [for (final p in local) fresh[p.key] ?? p];
    final seen = {for (final p in listed) p.key};
    return [
      ...listed,
      for (final p in remote)
        if (seen.add(p.key)) p,
    ];
  }

  /// [candidates] completed with the cached product of the barcode; nothing at all means the barcode
  /// cannot be told without the network.
  Future<BarcodeLookup> _withCache(
    String barcode,
    List<Product> candidates,
  ) async {
    final cached = await _cache.byBarcode(barcode);
    final all = cached == null ? candidates : _merge(candidates, [cached]);
    return all.isEmpty ? OfflineLookupUnavailable(barcode) : BarcodeFound(all);
  }
}
