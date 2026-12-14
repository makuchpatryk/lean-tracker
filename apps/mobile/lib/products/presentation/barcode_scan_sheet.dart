import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../domain/product_values.dart';
import 'product_providers.dart';

/// Opens the camera in a bottom sheet and returns the first barcode it reads (8-13 digits, FR-005), or
/// null when the user closes the sheet. It only reads the code: nothing is looked up, so the product
/// form can fill its barcode field from it.
Future<String?> showBarcodeScanSheet(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _BarcodeScanSheet(),
    );

class _BarcodeScanSheet extends ConsumerWidget {
  const _BarcodeScanSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;

    Widget notice(String text) => Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: nunito(15, AppWeights.regular, color: palette.ink),
        ),
      ),
    );

    final view = ref.watch(scannerViewBuilderProvider)(
      context,
      // A code that is not a product barcode is ignored, the camera keeps looking.
      onCode: (code) {
        if (isBarcode(code)) Navigator.of(context).pop(code);
      },
      permissionDenied: (_) => notice(l10n.scanPermissionDenied),
      unavailable: (_) => notice(l10n.scanCameraUnavailable),
    );

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.scanTitle,
                  style: nunito(18, AppWeights.extraBold, color: palette.ink),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  child: view,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
