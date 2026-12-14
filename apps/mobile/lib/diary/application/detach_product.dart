import '../../kernel/clock.dart';
import 'entry_repository.dart';

/// Lets go of a product that changed or was deleted (BR-007): every entry that was logged from it stays,
/// with the name and values it has, but becomes an entry typed in by hand, so it is no longer tied to a
/// product that no longer matches it. The user can still change its values.
class DetachProduct {
  const DetachProduct(this._repository, this._clock);

  final EntryRepository _repository;
  final Clock _clock;

  Future<SaveResult> call(String productId) =>
      _repository.detachProduct(productId, _clock.now().toUtc());
}
