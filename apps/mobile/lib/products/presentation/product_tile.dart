import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../domain/product.dart';
import 'favorite_star.dart';
import 'product_format.dart';

/// One product in a list: name, brand, values per 100 and a tag for the user's own or a shared product.
/// An own product also gets an edit button (FR-008), and every product a star (FR-009).
class ProductTile extends StatelessWidget {
  const ProductTile({
    required this.product,
    required this.onTap,
    this.onEdit,
    super.key,
  });

  final Product product;
  final VoidCallback onTap;

  /// Shown only for the user's own products.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final format = ProductFormat(l10n);
    final brand = product.brand;
    final tag = product.isMine
        ? l10n.productsMine
        : (product.source == ProductSource.own ? l10n.productsShared : null);
    final subtitle = [?brand, format.info(product), ?tag].join(' · ');

    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: palette.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.card),
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.buttonHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: nunito(16, AppWeights.bold, color: palette.ink),
                      ),
                      Text(
                        subtitle,
                        style: nunito(
                          13,
                          AppWeights.regular,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (onEdit != null)
            IconButton(
              onPressed: onEdit,
              tooltip: l10n.productsEditProduct,
              icon: Icon(Icons.edit_outlined, color: palette.muted),
            ),
          FavoriteStar(product: product),
        ],
      ),
    );
  }
}
