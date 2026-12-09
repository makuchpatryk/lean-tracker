import '../../kernel/clock.dart';
import '../../kernel/uuid.dart';
import '../domain/product.dart';
import 'product_ports.dart';

/// Marks a product as a favorite or removes the mark: the star (FR-009). Favorites have no limit.
/// Time and the id of a new row come from the injected clock and uuid.
class ToggleFavorite {
  const ToggleFavorite(this._favorites, this._clock, this._uuid);

  final FavoritesStore _favorites;
  final Clock _clock;
  final Uuid _uuid;

  Future<FavoriteToggle> call(Product product) async {
    try {
      return await _favorites.toggle(
        product,
        id: _uuid.v4(),
        now: _clock.now().toUtc(),
      );
    } on Exception {
      // A store error never crosses outward (AD5).
      return FavoriteToggle.notSaved;
    }
  }
}
