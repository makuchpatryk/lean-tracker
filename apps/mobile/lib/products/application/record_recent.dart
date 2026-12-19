import '../../kernel/clock.dart';
import '../domain/product.dart';
import '../domain/recent_product.dart';
import 'product_ports.dart';

/// Remembers a product the user just logged, with the quantity and unit used, so it heads the recents
/// (FR-009, BP-003). Keeps at most [recentsLimit] products: the store drops the oldest. An Open Food
/// Facts product is also marked as logged in the device cache, so the cache limit never drops it (AD13).
class RecordRecent {
  const RecordRecent(this._recents, this._clock, this._cache);

  final RecentsStore _recents;
  final Clock _clock;
  final OffProductCache _cache;

  /// Never throws: the entry is already saved, so a failure here is a value the caller may ignore (Q3).
  Future<RecentSave> call(
    Product product, {
    required double quantity,
    required RecentUnit unit,
  }) async {
    final now = _clock.now().toUtc();
    if (product.source == ProductSource.off) {
      await _markLogged(product, now);
    }
    try {
      return await _recents.record(
        product,
        quantity: quantity,
        unit: unit,
        now: now,
        limit: recentsLimit,
      );
    } on Exception {
      return const RecentNotSaved();
    }
  }

  /// Best effort like the recent itself: the cache never throws, and a failure is not worth failing for.
  Future<void> _markLogged(Product product, DateTime now) async {
    try {
      await _cache.markLogged(product, now: now);
    } on Exception {
      // The entry is saved; the product just stays unprotected.
    }
  }
}
