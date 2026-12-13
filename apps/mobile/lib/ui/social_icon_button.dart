import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import 'theme.dart';
import 'tokens.dart';

enum SocialIcon { google, apple }

/// Round icon-only button of a social sign-in provider. [label] is read by screen readers and shown as
/// the long-press tooltip; the icon itself carries no text.
class SocialIconButton extends StatelessWidget {
  const SocialIconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final SocialIcon icon;
  final String label;

  /// Shows a spinner instead of the icon and ignores taps.
  final bool loading;

  /// Null disables the button.
  final VoidCallback? onPressed;

  static const double _size = AppSpacing.buttonHeight;
  static const double _iconSize = 26;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Material(
          color: palette.surface,
          shape: CircleBorder(side: BorderSide(color: palette.line)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: loading ? null : onPressed,
            child: SizedBox.square(
              dimension: _size,
              child: Center(
                child: loading
                    ? SizedBox.square(
                        dimension: _iconSize - 2,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: palette.primary,
                        ),
                      )
                    : Opacity(
                        opacity: enabled ? 1 : 0.4,
                        child: CustomPaint(
                          size: const Size.square(_iconSize),
                          painter: _SocialIconPainter(icon, palette.ink),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SocialIconPainter extends CustomPainter {
  _SocialIconPainter(this.icon, this.inkColor);

  final SocialIcon icon;
  final Color inkColor;

  // Brand marks on a 24 x 24 grid. Google keeps its four official colors in both themes; Apple follows ink.
  static final _google = <(Path, Color)>[
    (
      parseSvgPathData(
        'M23.49 12.27c0-.79-.07-1.54-.19-2.27H12v4.51h6.47c-.29 1.48-1.14 2.73-2.4 3.58v3h3.86c2.26-2.09 3.56-5.17 3.56-8.82z',
      ),
      const Color(0xFF4285F4),
    ),
    (
      parseSvgPathData(
        'M12 24c3.24 0 5.95-1.08 7.93-2.91l-3.86-3c-1.08.72-2.45 1.16-4.07 1.16-3.13 0-5.78-2.11-6.73-4.96H1.29v3.09C3.26 21.3 7.31 24 12 24z',
      ),
      const Color(0xFF34A853),
    ),
    (
      parseSvgPathData(
        'M5.27 14.29c-.25-.72-.38-1.49-.38-2.29s.14-1.57.38-2.29V6.62H1.29C.47 8.24 0 10.06 0 12s.47 3.76 1.29 5.38l3.98-3.09z',
      ),
      const Color(0xFFFBBC05),
    ),
    (
      parseSvgPathData(
        'M12 4.75c1.77 0 3.35.61 4.6 1.8l3.42-3.42C17.95 1.19 15.24 0 12 0 7.31 0 3.26 2.7 1.29 6.62l3.98 3.09C6.22 6.86 8.87 4.75 12 4.75z',
      ),
      const Color(0xFFEA4335),
    ),
  ];

  static final _apple = parseSvgPathData(
    'M17.05 20.28c-.98.95-2.05.8-3.08.35-1.09-.46-2.09-.48-3.24 0-1.44.62-2.2.44-3.06-.35C2.79 15.25 3.51 7.59 9.05 7.31c1.35.07 2.29.74 3.08.8 1.18-.24 2.31-.93 3.57-.84 1.51.12 2.65.72 3.4 1.8-3.12 1.87-2.38 5.98.48 7.13-.57 1.5-1.31 2.99-2.54 4.09l.01-.01zM12.03 7.25c-.15-2.23 1.66-4.07 3.74-4.25.29 2.58-2.34 4.5-3.74 4.25z',
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    switch (icon) {
      case SocialIcon.google:
        for (final (path, color) in _google) {
          canvas.drawPath(path, Paint()..color = color);
        }
      case SocialIcon.apple:
        canvas.drawPath(_apple, Paint()..color = inkColor);
    }
  }

  @override
  bool shouldRepaint(_SocialIconPainter old) =>
      old.icon != icon || old.inkColor != inkColor;
}
