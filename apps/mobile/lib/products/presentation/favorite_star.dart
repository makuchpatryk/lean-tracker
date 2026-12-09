import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../application/product_ports.dart';
import '../domain/product.dart';
import 'product_providers.dart';

/// The star of a product: filled when it is a favorite, a tap marks or un-marks it (FR-009). A separate
/// button, so it never selects the product. It is disabled while a change is being saved, so a double
/// tap cannot toggle twice.
class FavoriteStar extends ConsumerStatefulWidget {
  const FavoriteStar({required this.product, super.key});

  final Product product;

  @override
  ConsumerState<FavoriteStar> createState() => _FavoriteStarState();
}

class _FavoriteStarState extends ConsumerState<FavoriteStar> {
  bool _busy = false;

  Future<void> _toggle() async {
    setState(() => _busy = true);
    final result = await ref.read(toggleFavoriteProvider)(widget.product);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == FavoriteToggle.notSaved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).errorFavoriteNotSaved),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final isFavorite =
        ref.watch(isFavoriteProvider(widget.product.key)).value ?? false;
    return IconButton(
      onPressed: _busy ? null : _toggle,
      tooltip: isFavorite ? l10n.favoriteRemove : l10n.favoriteAdd,
      isSelected: isFavorite,
      icon: Icon(Icons.star_border, color: palette.muted),
      selectedIcon: Icon(Icons.star, color: palette.primary),
    );
  }
}
