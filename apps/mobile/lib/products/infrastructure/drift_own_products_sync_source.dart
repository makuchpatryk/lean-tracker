import 'package:drift/drift.dart';

import '../../gen/models/base_unit.dart' as api;
import '../../gen/models/sync_own_product.dart';
import '../../kernel/limits/limits.dart';
import '../../sync/sync.dart';
import '../domain/product.dart';
import 'own_products_table.drift.dart';

/// The own products of one user as a [SyncSource] (FR-008, FR-013): pending rows go to the server as
/// `SyncOwnProduct` JSON, rows from the server are validated and written as not pending. Every query
/// filters by `user_id` (BR-001). A product the server refuses without a version of its own is kept
/// locally as a tombstone, not deleted: entries made from it keep their snapshot (BR-007).
class DriftOwnProductsSyncSource implements SyncSource {
  DriftOwnProductsSyncSource(this._db, this._userId)
    : _table = $OwnProductsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $OwnProductsTable _table;

  @override
  String get collection => 'products';

  Expression<bool> _pending($OwnProductsTable t) =>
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
        .write(const OwnProductsCompanion(pending: Value(false)));
  }

  @override
  Future<void> applyRemote(Map<String, Object?> json) async {
    final wire = _parse(json);
    if (wire == null) return;
    final companion = OwnProductsCompanion.insert(
      id: wire.id,
      userId: _userId,
      name: wire.name,
      brand: Value(wire.brand),
      barcode: Value(wire.barcode),
      baseUnit: wire.baseUnit.json!,
      kcalPer100: wire.kcalPer100,
      proteinPer100: wire.proteinPer100,
      fatPer100: wire.fatPer100,
      carbsPer100: wire.carbsPer100,
      servingSize: Value(wire.servingSize),
      isShared: Value(wire.isShared),
      updatedAt: wire.updatedAt.toUtc(),
      deletedAt: Value(wire.deletedAt?.toUtc()),
      pending: const Value(false),
    );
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

  /// The server refused the product and has no version of it: it becomes a local tombstone that is not
  /// pending, so it disappears from the lists but entries keep their snapshot (BR-007).
  @override
  Future<void> discard(String key) async {
    await (_db.update(
      _table,
    )..where((t) => t.id.equals(key) & t.userId.equals(_userId))).write(
      OwnProductsCompanion.custom(
        deletedAt: _table.updatedAt,
        pending: const Constant(false),
      ),
    );
  }

  @override
  Future<void> clear() async {
    await (_db.delete(_table)..where((t) => t.userId.equals(_userId))).go();
  }

  /// The row as contract JSON. Nothing is checked here: a row the server finds invalid comes back
  /// refused and is dropped, instead of staying pending for ever.
  Map<String, Object?> _toJson(OwnProductRow row) => SyncOwnProduct(
    id: row.id,
    name: row.name,
    brand: row.brand,
    barcode: row.barcode,
    baseUnit: api.BaseUnit.fromJson(row.baseUnit),
    kcalPer100: row.kcalPer100,
    proteinPer100: row.proteinPer100,
    fatPer100: row.fatPer100,
    carbsPer100: row.carbsPer100,
    servingSize: row.servingSize,
    isShared: row.isShared,
    updatedAt: row.updatedAt.toUtc(),
    deletedAt: row.deletedAt?.toUtc(),
  ).toJson();

  /// A valid remote product, or null. The input is untrusted: the shape of the contract, a known unit
  /// and the limits of FR-008.
  static SyncOwnProduct? _parse(Map<String, Object?> json) {
    final SyncOwnProduct wire;
    try {
      wire = SyncOwnProduct.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    bool within(double v, num min, num max) => v >= min && v <= max;
    final barcode = wire.barcode;
    final valid =
        wire.id.isNotEmpty &&
        ProductUnit.values.asNameMap().containsKey(wire.baseUnit.json) &&
        wire.name.isNotEmpty &&
        wire.name.length <= Limits.productNameMax &&
        (wire.brand?.length ?? 0) <= Limits.productBrandMax &&
        (barcode == null ||
            (barcode.length >= Limits.barcodeMin &&
                barcode.length <= Limits.barcodeMax &&
                RegExp(r'^[0-9]+$').hasMatch(barcode))) &&
        within(wire.kcalPer100, Limits.productKcalMin, Limits.productKcalMax) &&
        within(
          wire.proteinPer100,
          Limits.productMacroMin,
          Limits.productMacroMax,
        ) &&
        within(
          wire.fatPer100,
          Limits.productMacroMin,
          Limits.productMacroMax,
        ) &&
        within(
          wire.carbsPer100,
          Limits.productMacroMin,
          Limits.productMacroMax,
        ) &&
        (wire.servingSize == null ||
            within(
              wire.servingSize!,
              Limits.servingSizeMin,
              Limits.servingSizeMax,
            ));
    return valid ? wire : null;
  }
}
