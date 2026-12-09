import '../../kernel/clock.dart';
import '../domain/product.dart';
import '../domain/recent_product.dart';
import 'product_ports.dart';

/// Remembers a product the user just logged, with the quantity and unit used, so it heads the recents
/// (FR-009, BP-003). Keeps at most [recentsLimit] products: the store drops the oldest.
class RecordRecent {
  const RecordRecent(this._recents, this._clock);

  final RecentsStore _recents;
  final Clock _clock;

  /// Never throws: the entry is already saved, so a failure here is a value the caller may ignore (Q3).
  Future<RecentSave> call(
    Product product, {
    required double quantity,
    required RecentUnit unit,
  }) async {
    try {
      return await _recents.record(
        product,
        quantity: quantity,
        unit: unit,
        now: _clock.now().toUtc(),
        limit: recentsLimit,
      );
    } on Exception {
      return const RecentNotSaved();
    }
  }
}
