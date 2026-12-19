import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/screen_header.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/lookup_barcode.dart';
import '../domain/product.dart';
import '../domain/product_values.dart';
import 'product_providers.dart';
import 'product_tile.dart';

/// Scan a barcode and find its product (BP-001, FR-005). One candidate is picked at once, several are
/// listed for the user to choose from. An unknown barcode, or an offline lookup for a product that is
/// not on the device, offers to search by name or to add a product (barcode filled in, BR-008). A denied camera shows a message with a link to the system settings.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({
    required this.onPick,
    required this.onCreateOwn,
    required this.onSearchByName,
    super.key,
  });

  final void Function(Product product) onPick;

  /// Called with the scanned barcode, to pre-fill the own-product form.
  final void Function(String barcode) onCreateOwn;
  final VoidCallback onSearchByName;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  /// Null while the camera is scanning or a lookup runs.
  BarcodeLookup? _result;
  bool _lookingUp = false;

  Future<void> _onCode(String code) async {
    // The scanner reports a code again and again while it is in view; one lookup at a time. A code
    // that is not 8-13 digits is not a product barcode (FR-005) and is ignored.
    if (_lookingUp || _result != null || !isBarcode(code)) return;
    setState(() => _lookingUp = true);
    BarcodeLookup result;
    try {
      result = await ref.read(lookupBarcodeProvider)(code);
    } on Object {
      // The adapters keep their errors, but a lookup must never leave the scanner on its spinner: the user
      // gets the way out of an offline lookup (search by name, add a product).
      result = OfflineLookupUnavailable(code);
    }
    if (!mounted) return;
    setState(() {
      _lookingUp = false;
      _result = result;
    });
    if (result is BarcodeFound && result.candidates.length == 1) {
      widget.onPick(result.candidates.single);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final result = _result;

    final Widget body;
    if (result == null) {
      body = _scanner(context, l10n, palette);
    } else {
      body = switch (result) {
        BarcodeFound(:final candidates) => _candidates(l10n, candidates),
        BarcodeNotFound(:final barcode) => _message(
          l10n.scanNotFound(barcode),
          barcode,
          l10n,
          palette,
        ),
        OfflineLookupUnavailable(:final barcode) => _message(
          l10n.scanOfflineUnavailable,
          barcode,
          l10n,
          palette,
        ),
      };
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ScreenHeader(title: l10n.scanTitle),
              const SizedBox(height: 12),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scanner(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final view = ref.watch(scannerViewBuilderProvider)(
      context,
      onCode: _onCode,
      permissionDenied: (context) => _permissionDenied(l10n, palette),
      unavailable: (context) =>
          _notice(l10n.scanCameraUnavailable, l10n, palette),
    );
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: SizedBox.expand(child: view),
        ),
        if (_lookingUp)
          Center(
            child: Semantics(
              liveRegion: true,
              label: l10n.scanLookingUp,
              child: const CircularProgressIndicator(),
            ),
          ),
      ],
    );
  }

  Widget _permissionDenied(AppLocalizations l10n, AppPalette palette) =>
      ListView(
        children: [
          Text(
            l10n.scanPermissionDenied,
            style: nunito(15, AppWeights.regular, color: palette.ink),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: l10n.scanOpenSettings,
            onPressed: () => ref.read(openSystemSettingsProvider)(),
          ),
          const SizedBox(height: 8),
          SecondaryButton(
            label: l10n.scanSearchByName,
            onPressed: widget.onSearchByName,
          ),
        ],
      );

  /// A message with only the way back to the name search, for a camera that cannot start.
  Widget _notice(String text, AppLocalizations l10n, AppPalette palette) =>
      ListView(
        children: [
          Text(text, style: nunito(15, AppWeights.regular, color: palette.ink)),
          const SizedBox(height: 16),
          SecondaryButton(
            label: l10n.scanSearchByName,
            onPressed: widget.onSearchByName,
          ),
        ],
      );

  Widget _candidates(AppLocalizations l10n, List<Product> candidates) =>
      ListView(
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.scanPickTitle,
              style: nunito(
                18,
                AppWeights.extraBold,
                color: context.palette.ink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final product in candidates) ...[
            ProductTile(product: product, onTap: () => widget.onPick(product)),
            const SizedBox(height: 8),
          ],
        ],
      );

  Widget _message(
    String text,
    String barcode,
    AppLocalizations l10n,
    AppPalette palette,
  ) => ListView(
    children: [
      Text(text, style: nunito(15, AppWeights.regular, color: palette.ink)),
      const SizedBox(height: 16),
      PrimaryButton(
        label: l10n.productsAddOwn,
        onPressed: () => widget.onCreateOwn(barcode),
      ),
      const SizedBox(height: 8),
      SecondaryButton(
        label: l10n.scanSearchByName,
        onPressed: widget.onSearchByName,
      ),
    ],
  );
}
