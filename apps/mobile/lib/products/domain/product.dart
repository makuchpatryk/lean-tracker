/// How many recently used products the device keeps per user (FR-009, PRD §13 `recents`). Not a value
/// of the API contract, so it lives here and not in `kernel/limits`.
const recentsLimit = 20;

/// How many Open Food Facts products the device caches per user (AD13). Not a value of the API contract, so
/// it lives here and not in `kernel/limits`.
const offCacheLimit = 10000;

/// Unit the values of a product are stated per 100 of (PRD §13 `base_unit`).
enum ProductUnit { g, ml }

/// Where a product comes from (PRD §13): Open Food Facts, which the API asks live and the device caches,
/// or a user's own.
enum ProductSource { off, own }

/// A product a user can log. The device stores own products, favorites, recents and a cache of the Open
/// Food Facts products the API returned (AD13).
final class Product {
  const Product({
    required this.id,
    required this.source,
    required this.name,
    required this.unit,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.fatPer100,
    required this.carbsPer100,
    required this.updatedAt,
    this.brand,
    this.barcode,
    this.servingSize,
    this.isShared = false,
    this.isMine = false,
    this.deletedAt,
  });

  final String id;
  final ProductSource source;
  final String name;
  final String? brand;
  final String? barcode;
  final ProductUnit unit;
  final double kcalPer100;
  final double proteinPer100;
  final double fatPer100;
  final double carbsPer100;

  /// Size of one serving in [unit], or null.
  final double? servingSize;
  final bool isShared;

  /// True when the signed-in user is the author (an own product of theirs).
  final bool isMine;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Key of the product in favorites and recents (PRD §13): `off:{barcode}` or `own:{product_id}`.
  String get key => switch (source) {
    ProductSource.off => 'off:$barcode',
    ProductSource.own => 'own:$id',
  };

  Product copyWith({
    String? name,
    String? brand,
    String? barcode,
    ProductUnit? unit,
    double? kcalPer100,
    double? proteinPer100,
    double? fatPer100,
    double? carbsPer100,
    double? servingSize,
    bool? isShared,
    DateTime? updatedAt,
    DateTime? deletedAt,
  }) => Product(
    id: id,
    source: source,
    name: name ?? this.name,
    brand: brand ?? this.brand,
    barcode: barcode ?? this.barcode,
    unit: unit ?? this.unit,
    kcalPer100: kcalPer100 ?? this.kcalPer100,
    proteinPer100: proteinPer100 ?? this.proteinPer100,
    fatPer100: fatPer100 ?? this.fatPer100,
    carbsPer100: carbsPer100 ?? this.carbsPer100,
    servingSize: servingSize ?? this.servingSize,
    isShared: isShared ?? this.isShared,
    isMine: isMine,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt ?? this.deletedAt,
  );
}
