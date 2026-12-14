import '../../kernel/clock.dart';
import '../../kernel/local_date.dart';
import '../domain/diary_entry.dart';
import '../domain/meal.dart';
import '../domain/product_snapshot.dart';
import '../domain/quantity.dart';
import '../domain/units.dart';
import 'entry_repository.dart';
import 'entry_usage_recorder.dart';

/// Result of [EditEntry].
sealed class EditEntryResult {
  const EditEntryResult();
}

final class EntryEdited extends EditEntryResult {
  const EntryEdited(this.entry);

  final DiaryEntry entry;
}

/// The quantity text is not valid (BR-003).
final class EditQuantityRejected extends EditEntryResult {
  const EditQuantityRejected();
}

/// The unit does not fit the entry's snapshot (BR-006).
final class EditUnitRejected extends EditEntryResult {
  const EditUnitRejected(this.error);

  final EntryError error;
}

/// No live entry has this id.
final class EditEntryNotFound extends EditEntryResult {
  const EditEntryNotFound();
}

/// The new values point at another product than the entry has, and the entry was not typed in by hand.
final class EditSnapshotRejected extends EditEntryResult {
  const EditSnapshotRejected();
}

final class EditNotSaved extends EditEntryResult {
  const EditNotSaved();
}

/// Changes an entry's quantity, unit, meal and date (FR-004). Its snapshot stays (BR-007), except that
/// [call]'s `snapshot` may give it the new values of its own product, or turn an entry typed in by hand
/// into the entry of a new own product. After the save, a product that
/// is not typed in by hand goes to the recents again (FR-009).
class EditEntry {
  const EditEntry(this._repository, this._clock, this._recorder);

  final EntryRepository _repository;
  final Clock _clock;
  final EntryUsageRecorder _recorder;

  Future<EditEntryResult> call({
    required String id,
    required String quantityText,
    required EntryUnit unit,
    required Meal meal,
    required LocalDate date,
    ProductSnapshot? snapshot,
  }) async {
    final quantity = switch (parseQuantity(quantityText)) {
      ValidQuantity(:final value) => value,
      InvalidQuantity() => null,
    };
    if (quantity == null) return const EditQuantityRejected();

    final existing = await _repository.findById(id);
    if (existing == null) return const EditEntryNotFound();

    // New values may only describe the product the entry already has (the user edited that product), or
    // turn an entry typed in by hand into the entry of a new own product. Nothing else changes a snapshot.
    if (snapshot != null) {
      final from = existing.snapshot;
      final sameProduct =
          snapshot.source == from.source &&
          snapshot.sourceRef == from.sourceRef;
      final becomesOwn =
          from.source == EntrySource.manual &&
          snapshot.source == EntrySource.own;
      if (!sameProduct && !becomesOwn) return const EditSnapshotRejected();
    }

    final revised = existing.revise(
      snapshot: snapshot,
      quantity: quantity,
      unit: unit,
      meal: meal,
      entryDate: date,
      now: _clock.now().toUtc(),
    );
    return switch (revised) {
      EntryRejected(:final error) => EditUnitRejected(error),
      EntryOk(:final entry) => switch (await _repository.save(entry)) {
        Saved() => await _saved(entry),
        SaveFailed() => const EditNotSaved(),
      },
    };
  }

  Future<EditEntryResult> _saved(DiaryEntry entry) async {
    await recordEntryUsage(_recorder, entry);
    return EntryEdited(entry);
  }
}
