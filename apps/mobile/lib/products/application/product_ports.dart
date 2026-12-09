import '../domain/product.dart';
import '../domain/recent_product.dart';

/// The products stored on the device: the user's own products, favorites and recents. Declared by the
/// use cases, implemented in `infrastructure`. One instance serves one signed-in user, so no method
/// takes a user id and none can reach another user's rows (BR-001).
abstract interface class LocalProducts {
  /// Live products whose name contains [query], without duplicates: favorites first, then recents,
  /// then own products (FR-006).
  Future<List<Product>> search(String query);

  /// Live products with that barcode: the user's own first, then favorite and recent snapshots.
  Future<List<Product>> byBarcode(String code);

  /// The user's live own product [id], or null.
  Future<Product?> findOwn(String id);

  /// The user's live own products with that barcode (at most one, D-68).
  Future<List<Product>> ownWithBarcode(String code);

  /// Inserts or replaces an own product (a soft delete is a save with `deletedAt` set).
  Future<LocalSave> saveOwn(Product product);
}

/// Result of [LocalProducts.saveOwn]. Failures are values, never exceptions (AD5).
sealed class LocalSave {
  const LocalSave();
}

final class LocalSaved extends LocalSave {
  const LocalSaved();
}

final class LocalSaveFailed extends LocalSave {
  const LocalSaveFailed();
}

/// The user's favorite products, kept on the device (FR-009). Like [LocalProducts], one instance serves
/// one signed-in user (BR-001).
abstract interface class FavoritesStore {
  /// The live favorites, most recently marked first. Emits again after every change.
  Stream<List<Product>> watchFavorites();

  /// Whether the product with [key] is a live favorite. Emits again after every change.
  Stream<bool> watchIsFavorite(String key);

  /// Un-marks [product] when it is a favorite (soft delete, D-68) and marks it otherwise with a new row
  /// [id]. Reading and writing happen together, so a double tap never leaves two live rows.
  Future<FavoriteToggle> toggle(
    Product product, {
    required String id,
    required DateTime now,
  });
}

/// Result of [FavoritesStore.toggle]. Failures are values, never exceptions (AD5).
enum FavoriteToggle { added, removed, notSaved }

/// The products the user logged lately, kept on the device (FR-009).
abstract interface class RecentsStore {
  /// The recents, last used first; a tie goes to the smaller product key. Emits again after every change.
  Stream<List<RecentProduct>> watchRecents();

  /// Stores [product] as used at [now] with [quantity] and [unit], replacing its earlier row, and drops
  /// the rows beyond the [limit] newest.
  Future<RecentSave> record(
    Product product, {
    required double quantity,
    required RecentUnit unit,
    required DateTime now,
    required int limit,
  });
}

/// Result of [RecentsStore.record].
sealed class RecentSave {
  const RecentSave();
}

final class RecentSaved extends RecentSave {
  const RecentSaved();
}

/// The recent could not be written; nothing changed.
final class RecentNotSaved extends RecentSave {
  const RecentNotSaved();
}

/// The products API: search and lookup across own, shared and Open Food Facts products, plus the
/// own-product writes that make sharing work (BR-009).
abstract interface class ProductsApi {
  Future<RemoteResult<List<Product>>> search(String query);

  Future<RemoteResult<List<Product>>> byBarcode(String code);

  /// Sends a new or changed own product. Until sync arrives in M6, a failure is not retried here.
  Future<RemoteResult<void>> push(Product product);

  Future<RemoteResult<void>> delete(String id);
}

/// Result of a call to [ProductsApi].
sealed class RemoteResult<T> {
  const RemoteResult();
}

final class RemoteOk<T> extends RemoteResult<T> {
  const RemoteOk(this.value);

  final T value;
}

/// No connection or timeout: the call may work later.
final class RemoteOffline<T> extends RemoteResult<T> {
  const RemoteOffline();
}

/// The API refused or failed: not worth showing as "offline".
final class RemoteFailed<T> extends RemoteResult<T> {
  const RemoteFailed();
}
