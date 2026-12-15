import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../domain/barcode_bars.dart';

/// A product barcode as the user sees it on a package: black bars on a white card with the digits under
/// them (read only). The card is white in the dark theme too, because a scanner needs dark bars on a light
/// ground. A code that has no bars (see [barcodeBars]) is shown as its number alone.
class BarcodeView extends StatelessWidget {
  const BarcodeView({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bars = barcodeBars(code);
    return Semantics(
      label: l10n.productBarcodeSemantics(code),
      excludeSemantics: true,
      child: bars == null
          ? Text(
              code,
              style: nunito(
                17,
                AppWeights.semiBold,
                color: context.palette.ink,
              ),
            )
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.palette.line),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 64,
                    width: double.infinity,
                    child: CustomPaint(painter: _BarsPainter(bars)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    code,
                    style: nunito(
                      15,
                      AppWeights.semiBold,
                      color: Colors.black,
                    ).copyWith(letterSpacing: 2),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Draws [bars] edge to edge, one module as wide as the width allows, and joins neighbouring bars.
class _BarsPainter extends CustomPainter {
  const _BarsPainter(this.bars);

  final List<bool> bars;

  @override
  void paint(Canvas canvas, Size size) {
    final module = size.width / bars.length;
    final paint = Paint()..color = Colors.black;
    var i = 0;
    while (i < bars.length) {
      if (!bars[i]) {
        i++;
        continue;
      }
      final start = i;
      while (i < bars.length && bars[i]) {
        i++;
      }
      canvas.drawRect(
        Rect.fromLTWH(start * module, 0, (i - start) * module, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => !listEquals(old.bars, bars);
}
