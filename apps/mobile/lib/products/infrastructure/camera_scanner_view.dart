import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// The camera preview that reads EAN-13, EAN-8, UPC-A and UPC-E barcodes (FR-005). It is the only
/// place `mobile_scanner` is used; screens get it through a builder provider that `app/` overrides
/// (ARCHITECTURE: plugins only in `infrastructure`).
///
/// [onCode] gets the raw digits of each newly seen barcode. When the user has denied the camera,
/// [permissionDenied] is shown instead of the preview; any other camera failure shows [unavailable].
Widget cameraScannerView(
  BuildContext context, {
  required void Function(String code) onCode,
  required WidgetBuilder permissionDenied,
  required WidgetBuilder unavailable,
}) => CameraScannerView(
  onCode: onCode,
  permissionDenied: permissionDenied,
  unavailable: unavailable,
);

class CameraScannerView extends StatefulWidget {
  const CameraScannerView({
    required this.onCode,
    required this.permissionDenied,
    required this.unavailable,
    super.key,
  });

  final void Function(String code) onCode;
  final WidgetBuilder permissionDenied;
  final WidgetBuilder unavailable;

  @override
  State<CameraScannerView> createState() => _CameraScannerViewState();
}

class _CameraScannerViewState extends State<CameraScannerView> {
  final _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: _controller,
    onDetect: (capture) {
      for (final barcode in capture.barcodes) {
        final value = barcode.rawValue;
        if (value != null) {
          widget.onCode(value);
          return;
        }
      }
    },
    errorBuilder: (context, error) =>
        error.errorCode == MobileScannerErrorCode.permissionDenied
        ? widget.permissionDenied(context)
        : widget.unavailable(context),
  );
}
