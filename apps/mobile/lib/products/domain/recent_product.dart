import 'product.dart';

/// The unit a quantity was last logged in. The products module declares its own type (AD3): the diary's
/// `EntryUnit` is not imported here.
enum RecentUnit { g, ml, serving }

/// A recently used product with the quantity and unit of its last use, so the entry form can open
/// pre-filled (BP-003).
final class RecentProduct {
  const RecentProduct({
    required this.product,
    required this.quantity,
    required this.unit,
    required this.usedAt,
  });

  final Product product;
  final double quantity;
  final RecentUnit unit;
  final DateTime usedAt;
}
