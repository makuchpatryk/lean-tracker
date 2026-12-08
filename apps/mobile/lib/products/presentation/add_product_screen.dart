import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/app_text_field.dart';
import '../../ui/screen_header.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/search_products.dart';
import '../domain/product.dart';
import 'product_providers.dart';
import 'product_tile.dart';

/// Pick the product to log: name search with favorites and recents first (BP-002, FR-006), a scan
/// button (BP-001) and, when nothing is found, the choice to add an own product or to log without one
/// (BR-008). Navigation is up to the caller; [title] is the header, such as "Add to: Lunch".
class AddProductScreen extends ConsumerStatefulWidget {
  const AddProductScreen({
    required this.title,
    required this.onPick,
    required this.onScan,
    required this.onCreateOwn,
    required this.onEnterWithout,
    required this.onEdit,
    super.key,
  });

  final String title;
  final void Function(Product product) onPick;
  final VoidCallback onScan;
  final VoidCallback onCreateOwn;
  final VoidCallback onEnterWithout;
  final void Function(Product product) onEdit;

  @override
  ConsumerState<AddProductScreen> createState() => _AddProductScreenState();
}

/// Pause after the last keystroke before the name search runs: one request per typing pause.
const _debounce = Duration(milliseconds: 300);

class _AddProductScreenState extends ConsumerState<AddProductScreen> {
  final _query = TextEditingController();
  ProductSearch? _result;
  Timer? _pending;

  /// Counts searches so a slow answer to an older query never replaces a newer one.
  int _searchId = 0;

  @override
  void dispose() {
    _pending?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _searchAfterPause(String text) {
    _pending?.cancel();
    _pending = Timer(_debounce, () => _search(text));
  }

  /// The keyboard's search key does not wait for the pause.
  void _searchNow(String text) {
    _pending?.cancel();
    _search(text);
  }

  Future<void> _search(String text) async {
    final id = ++_searchId;
    final result = await ref.read(searchProductsProvider)(text);
    if (!mounted || id != _searchId) return;
    setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final result = _result;
    final found = result is SearchResults ? result : null;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            ScreenHeader(title: widget.title),
            const SizedBox(height: 12),
            AppTextField(
              label: l10n.productsSearchLabel,
              controller: _query,
              textInputAction: TextInputAction.search,
              onChanged: _searchAfterPause,
              onSubmitted: _searchNow,
            ),
            const SizedBox(height: 12),
            SecondaryButton(label: l10n.productsScan, onPressed: widget.onScan),
            const SizedBox(height: 16),
            if (found != null && found.onlineResultsMissing)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  l10n.productsOfflineResults,
                  style: nunito(13, AppWeights.regular, color: palette.muted),
                ),
              ),
            if (found != null)
              for (final product in found.products) ...[
                ProductTile(
                  product: product,
                  onTap: () => widget.onPick(product),
                  onEdit: product.isMine && product.source == ProductSource.own
                      ? () => widget.onEdit(product)
                      : null,
                ),
                const SizedBox(height: 8),
              ],
            if (found != null && found.products.isEmpty) ...[
              Text(
                l10n.productsNoResults,
                style: nunito(15, AppWeights.regular, color: palette.muted),
              ),
              const SizedBox(height: 12),
            ],
            // Without a product to pick the user can always add one or log without one (BR-008).
            if (found == null || found.products.isEmpty) ...[
              PrimaryButton(
                label: l10n.productsAddOwn,
                onPressed: widget.onCreateOwn,
              ),
              const SizedBox(height: 8),
              SecondaryButton(
                label: l10n.productsEnterWithout,
                onPressed: widget.onEnterWithout,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
