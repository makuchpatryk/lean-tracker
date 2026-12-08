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

/// No network and the barcode is not stored on the device: `OFFLINE_LOOKUP_UNAVAILABLE` (BR-014,
/// FR-005). The user can search local products or add an own product.
final class OfflineLookupUnavailable extends BarcodeLookup {
  const OfflineLookupUnavailable(this.barcode);

  final String barcode;
}

/// Barcode lookup (BP-001, FR-005): the device first, then the API.
class LookupBarcode {
  const LookupBarcode(this._local, this._api);

  final LocalProducts _local;
  final ProductsApi _api;

  Future<BarcodeLookup> call(String barcode) async {
    final local = await _local.byBarcode(barcode);
    if (local.isNotEmpty) return BarcodeFound(local);

    return switch (await _api.byBarcode(barcode)) {
      RemoteOk(:final value) when value.isNotEmpty => BarcodeFound(value),
      RemoteOk() => BarcodeNotFound(barcode),
      RemoteOffline() || RemoteFailed() => OfflineLookupUnavailable(barcode),
    };
  }
}
