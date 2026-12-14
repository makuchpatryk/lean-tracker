import 'package:drift/drift.dart';

import '../../gen/models/base_unit.dart' as api;
import '../../gen/models/sync_entry.dart';
import '../../gen/models/sync_entry_source.dart';
import '../../kernel/limits/limits.dart';
import '../../kernel/local_date.dart';
import '../../sync/sync.dart';
import '../domain/diary_entry.dart';
import '../domain/meal.dart';
import '../domain/product_snapshot.dart';
import '../domain/units.dart';
import 'diary_entries_table.drift.dart';

/// The diary entries of one user as a [SyncSource] (FR-013): pending rows go to the server as
/// `SyncEntry` JSON, rows from the server are validated and written as not pending. Every query filters
/// by `user_id` (BR-001).
class DriftEntriesSyncSource implements SyncSource {
  DriftEntriesSyncSource(this._db, this._userId)
    : _table = $DiaryEntriesTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $DiaryEntriesTable _table;

  @override
  String get collection => 'entries';

  Expression<bool> _pending($DiaryEntriesTable t) =>
      t.userId.equals(_userId) & t.pending.equals(true);

  @override
  Stream<int> watchPendingCount() {
    final count = _table.id.count();
    final query = _db.selectOnly(_table)
      ..addColumns([count])
      ..where(_pending(_table));
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  @override
  Future<List<SyncRecord>> pending(int limit) async {
    final query = _db.select(_table)
      ..where(_pending)
      ..orderBy([
        (t) => OrderingTerm.asc(t.updatedAt),
        (t) => OrderingTerm.asc(t.id),
      ])
      ..limit(limit);
    return [
      for (final row in await query.get())
        SyncRecord(
          key: row.id,
          updatedAt: row.updatedAt.toUtc(),
          json: _toJson(row),
        ),
    ];
  }

  @override
  Future<Set<String>> pendingKeys() async {
    final query = _db.selectOnly(_table)
      ..addColumns([_table.id])
      ..where(_pending(_table));
    return {for (final row in await query.get()) row.read(_table.id)!};
  }

  @override
  String? keyOf(Map<String, Object?> json) => _parse(json)?.id;

  @override
  Future<void> markSynced(String key, DateTime updatedAt) async {
    await (_db.update(_table)..where(
          (t) =>
              t.id.equals(key) &
              t.userId.equals(_userId) &
              t.updatedAt.equals(updatedAt),
        ))
        .write(const DiaryEntriesCompanion(pending: Value(false)));
  }

  @override
  Future<void> applyRemote(Map<String, Object?> json) async {
    final entry = _parse(json);
    if (entry == null) return;
    final companion = entry.toCompanion(_userId);
    await _db
        .into(_table)
        .insert(
          companion,
          onConflict: DoUpdate(
            (_) => companion,
            where: (old) => old.userId.equals(_userId),
          ),
        );
  }

  @override
  Future<void> discard(String key) async {
    await (_db.delete(
      _table,
    )..where((t) => t.id.equals(key) & t.userId.equals(_userId))).go();
  }

  @override
  Future<void> clear() async {
    await (_db.delete(_table)..where((t) => t.userId.equals(_userId))).go();
  }

  /// The row as contract JSON. Nothing is checked here: a row the server finds invalid comes back
  /// refused and is dropped, instead of staying pending for ever.
  Map<String, Object?> _toJson(DiaryEntryRow row) => SyncEntry(
    id: row.id,
    entryDate: row.entryDate,
    meal: row.meal,
    productName: row.productName,
    source: SyncEntrySource.fromJson(row.source),
    sourceRef: row.sourceRef,
    baseUnit: api.BaseUnit.fromJson(row.baseUnit),
    kcalPer100: row.kcalPer100,
    proteinPer100: row.proteinPer100,
    fatPer100: row.fatPer100,
    carbsPer100: row.carbsPer100,
    quantity: row.quantity,
    unit: row.unit,
    servingSize: row.servingSize,
    updatedAt: row.updatedAt.toUtc(),
    deletedAt: row.deletedAt?.toUtc(),
  ).toJson();

  /// A valid remote entry, or null. The input is untrusted: the JSON must have the contract's shape, a
  /// real day, a known meal, source and units, a quantity as BR-003 allows and a unit as BR-006 allows.
  static _RemoteEntry? _parse(Map<String, Object?> json) {
    final SyncEntry wire;
    try {
      wire = SyncEntry.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    final date = LocalDate.parseIso(wire.entryDate);
    final meal =
        wire.meal.runes.length >= Limits.mealIdMin &&
            wire.meal.runes.length <= Limits.mealIdMax
        ? Meal(wire.meal)
        : null;
    final source = EntrySource.values.asNameMap()[wire.source.json];
    final baseUnit = BaseUnit.values.asNameMap()[wire.baseUnit.json];
    final unit = EntryUnit.values.asNameMap()[wire.unit];
    if (date == null ||
        meal == null ||
        source == null ||
        baseUnit == null ||
        unit == null ||
        wire.id.isEmpty ||
        wire.productName.isEmpty ||
        !_isQuantity(wire.quantity) ||
        ![
          wire.kcalPer100,
          wire.proteinPer100,
          wire.fatPer100,
          wire.carbsPer100,
        ].every((v) => v.isFinite && v >= 0) ||
        (wire.servingSize != null &&
            !(wire.servingSize!.isFinite && wire.servingSize! > 0))) {
      return null;
    }
    final created = DiaryEntry.create(
      id: wire.id,
      entryDate: date,
      meal: meal,
      snapshot: ProductSnapshot(
        name: wire.productName,
        baseUnit: baseUnit,
        kcalPer100: wire.kcalPer100,
        proteinPer100: wire.proteinPer100,
        fatPer100: wire.fatPer100,
        carbsPer100: wire.carbsPer100,
        servingSize: wire.servingSize,
        source: source,
        sourceRef: wire.sourceRef,
      ),
      quantity: wire.quantity,
      unit: unit,
      updatedAt: wire.updatedAt.toUtc(),
    );
    return switch (created) {
      EntryOk(:final entry) => _RemoteEntry(entry, wire.deletedAt?.toUtc()),
      EntryRejected() => null,
    };
  }

  /// BR-003: 0.1 to 10000 with at most one decimal.
  static bool _isQuantity(double q) =>
      q.isFinite &&
      q >= Limits.quantityMin &&
      q <= Limits.quantityMax &&
      ((q * 10).round() / 10 - q).abs() < 1e-9;
}

/// A validated entry from the server together with its tombstone time.
class _RemoteEntry {
  const _RemoteEntry(this.entry, this.deletedAt);

  final DiaryEntry entry;
  final DateTime? deletedAt;

  String get id => entry.id;

  DiaryEntriesCompanion toCompanion(String userId) {
    final s = entry.snapshot;
    return DiaryEntriesCompanion.insert(
      id: entry.id,
      userId: userId,
      entryDate: entry.entryDate.toIso(),
      meal: entry.meal.id,
      productName: s.name,
      source: s.source.name,
      sourceRef: Value(s.sourceRef),
      baseUnit: s.baseUnit.name,
      kcalPer100: s.kcalPer100,
      proteinPer100: s.proteinPer100,
      fatPer100: s.fatPer100,
      carbsPer100: s.carbsPer100,
      quantity: entry.quantity,
      unit: entry.unit.name,
      servingSize: Value(s.servingSize),
      updatedAt: entry.updatedAt,
      deletedAt: Value(deletedAt),
      pending: const Value(false),
    );
  }
}
