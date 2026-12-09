import '../domain/diary_entry.dart';
import '../domain/product_snapshot.dart';
import '../domain/units.dart';

/// Tells the products module that an entry used a product, so it heads the recents (FR-009). Declared
/// here because the diary must not import the products module (ARCHITECTURE AD3); `app/` plugs in an
/// adapter over the products module.
abstract interface class EntryUsageRecorder {
  /// Best effort: the entry is already saved, so a failure is swallowed by the adapter and never
  /// reaches the user (Q3).
  Future<void> record(
    ProductSnapshot snapshot,
    double quantity,
    EntryUnit unit,
  );
}

/// Records the use of the product of a saved [entry]. Food typed in by hand has no product, so it never
/// reaches the recents (FR-009). A recorder error does not change the outcome of the save (Q3).
Future<void> recordEntryUsage(
  EntryUsageRecorder recorder,
  DiaryEntry entry,
) async {
  if (entry.snapshot.source == EntrySource.manual) return;
  try {
    await recorder.record(entry.snapshot, entry.quantity, entry.unit);
  } on Exception {
    // Best effort: the entry stays saved and the user is not told (Q3).
  }
}
