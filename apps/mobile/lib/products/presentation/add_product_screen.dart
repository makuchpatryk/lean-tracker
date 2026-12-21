import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_text_field.dart';
import '../../ui/screen_header.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/search_products.dart';
import '../domain/product.dart';
import '../domain/recent_product.dart';
import 'product_providers.dart';
import 'product_tile.dart';

/// Pick the product to log, in three tabs: name search with favorites and recents first (BP-002, FR-006),
/// beside the search field a scan icon (BP-001) and an "add product" icon, always there, for the form that
/// either saves an own product or logs values without one (BR-008); the favorites; and the recents, which come back with
/// their last quantity and unit (BP-003). An own product has an edit button in every tab. Navigation is up
/// to the caller; [title] is the header, such as "Add to: Lunch".
class AddProductScreen extends ConsumerStatefulWidget {
  const AddProductScreen({
    required this.title,
    required this.onPick,
    required this.onPickRecent,
    required this.onScan,
    required this.onCreateOwn,
    required this.onEdit,
    super.key,
  });

  final String title;
  final void Function(Product product) onPick;

  /// A product of the Recents tab, with the quantity and unit it was last used with (BP-003).
  final void Function(RecentProduct recent) onPickRecent;
  final VoidCallback onScan;
  final VoidCallback onCreateOwn;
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
  StreamSubscription<ProductSearch>? _subscription;

  @override
  void dispose() {
    _pending?.cancel();
    unawaited(_subscription?.cancel());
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

  /// The device's products arrive first, the complete result when the API has answered. A new query
  /// cancels the subscription of the older one, so a slow answer never replaces a newer one.
  void _search(String text) {
    unawaited(_subscription?.cancel());
    _subscription = ref
        .read(searchProductsProvider)(text)
        .listen(
          (result) {
            if (mounted) setState(() => _result = result);
          },
          onError: (Object _) {
            // A failed search shows no results rather than a stuck one (AD5).
            if (!mounted) return;
            setState(
              () =>
                  _result = const SearchResults([], onlineResultsMissing: true),
            );
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.screenPadding,
                  AppSpacing.screenPadding,
                  0,
                ),
                child: ScreenHeader(
                  title: widget.title,
                  trailing: IconButton(
                    onPressed: widget.onCreateOwn,
                    tooltip: l10n.productsAddOwn,
                    icon: Icon(Icons.add, color: context.palette.ink),
                  ),
                ),
              ),
              TabBar(
                tabs: [
                  Tab(text: l10n.tabSearch),
                  Tab(text: l10n.tabFavorites),
                  Tab(text: l10n.tabRecents),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _searchTab(context),
                    _FavoritesTab(onPick: widget.onPick, onEdit: widget.onEdit),
                    _RecentsTab(
                      onPick: widget.onPickRecent,
                      onEdit: widget.onEdit,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchTab(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final result = _result;
    final found = result is SearchResults ? result : null;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        AppTextField(
          label: l10n.productsSearchLabel,
          controller: _query,
          textInputAction: TextInputAction.search,
          onChanged: _searchAfterPause,
          onSubmitted: _searchNow,
          trailing: _FieldAction(
            icon: Icons.barcode_reader,
            tooltip: l10n.productsScan,
            onPressed: widget.onScan,
          ),
        ),
        const SizedBox(height: 16),
        if (found != null && found.onlinePending)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              liveRegion: true,
              label: l10n.productsSearchingOnline,
              child: const LinearProgressIndicator(),
            ),
          ),
        if (found != null &&
            (found.onlineResultsMissing || found.offResultsMissing))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              found.onlineResultsMissing
                  ? l10n.productsOfflineResults
                  : l10n.productsOffUnavailable,
              style: nunito(13, AppWeights.regular, color: palette.muted),
            ),
          ),
        if (found != null)
          for (final product in found.products) ...[
            ProductTile(
              product: product,
              onTap: () => widget.onPick(product),
              onEdit: _editOf(product, widget.onEdit),
            ),
            const SizedBox(height: 8),
          ],
        if (found != null && found.products.isEmpty)
          Text(
            l10n.productsNoResults,
            style: nunito(15, AppWeights.regular, color: palette.muted),
          ),
      ],
    );
  }
}

/// A quiet icon button next to the search field, centred on the field's box.
class _FieldAction extends StatelessWidget {
  const _FieldAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: AppSpacing.fieldHeight,
    child: IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, color: context.palette.muted),
    ),
  );
}

/// The edit button of a tile: only the user's own products can be edited (FR-008).
VoidCallback? _editOf(Product product, void Function(Product) onEdit) =>
    product.isMine && product.source == ProductSource.own
    ? () => onEdit(product)
    : null;

/// The favorites, most recently marked first (FR-009).
class _FavoritesTab extends ConsumerWidget {
  const _FavoritesTab({required this.onPick, required this.onEdit});

  final void Function(Product product) onPick;
  final void Function(Product product) onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _ProductList(
      emptyText: l10n.favoritesEmpty,
      products: ref.watch(favoritesProvider),
      tiles: (products) => [
        for (final product in products)
          ProductTile(
            product: product,
            onTap: () => onPick(product),
            onEdit: _editOf(product, onEdit),
          ),
      ],
    );
  }
}

/// The recents, last used first; a tap opens the form with the last quantity and unit (BP-003).
class _RecentsTab extends ConsumerWidget {
  const _RecentsTab({required this.onPick, required this.onEdit});

  final void Function(RecentProduct recent) onPick;
  final void Function(Product product) onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _ProductList(
      emptyText: l10n.recentsEmpty,
      products: ref.watch(recentsProvider),
      tiles: (recents) => [
        for (final recent in recents)
          ProductTile(
            product: recent.product,
            onTap: () => onPick(recent),
            onEdit: _editOf(recent.product, onEdit),
          ),
      ],
    );
  }
}

/// A list of tiles with a loading state and a text for the empty list.
class _ProductList<T> extends StatelessWidget {
  const _ProductList({
    required this.emptyText,
    required this.products,
    required this.tiles,
  });

  final String emptyText;
  final AsyncValue<List<T>> products;
  final List<Widget> Function(List<T> items) tiles;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: products.when(
        loading: () => const [Center(child: CircularProgressIndicator())],
        error: (_, _) => [
          Text(
            l10n.errorUnknown,
            style: nunito(15, AppWeights.regular, color: palette.error),
          ),
        ],
        data: (items) => items.isEmpty
            ? [
                Text(
                  emptyText,
                  style: nunito(15, AppWeights.regular, color: palette.muted),
                ),
              ]
            : [
                for (final tile in tiles(items)) ...[
                  tile,
                  const SizedBox(height: 8),
                ],
              ],
      ),
    );
  }
}
