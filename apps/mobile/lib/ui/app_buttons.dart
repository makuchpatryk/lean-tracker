import 'package:flutter/material.dart';

import 'theme.dart';
import 'tokens.dart';

enum _Kind { primary, secondary }

/// Filled pill button of the DESIGN boards (primary color).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Shows a spinner instead of the label and ignores taps; the button keeps its enabled look.
  final bool loading;

  @override
  Widget build(BuildContext context) => _PillButton(
    kind: _Kind.primary,
    label: label,
    onPressed: onPressed,
    loading: loading,
  );
}

/// Outlined pill button of the DESIGN boards (surface color, line border).
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Shows a spinner instead of the label and ignores taps; the button keeps its enabled look.
  final bool loading;

  @override
  Widget build(BuildContext context) => _PillButton(
    kind: _Kind.secondary,
    label: label,
    onPressed: onPressed,
    loading: loading,
  );
}

/// Borderless link-style button with a 48 dp touch target.
class LinkButton extends StatelessWidget {
  const LinkButton({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(AppSpacing.touchTarget, AppSpacing.touchTarget),
        foregroundColor: palette.primary,
      ),
      child: Text(label, style: nunito(14, AppWeights.semiBold)),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.kind,
    required this.label,
    required this.onPressed,
    required this.loading,
  });

  final _Kind kind;
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final primary = kind == _Kind.primary;
    final foreground = primary ? palette.onPrimary : palette.ink;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.buttonHeight),
      child: FilledButton(
        // While loading the button is inert (null onPressed) but is not drawn as disabled.
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
          backgroundColor: primary ? palette.primary : palette.surface,
          foregroundColor: foreground,
          disabledBackgroundColor: loading
              ? (primary ? palette.primary : palette.surface)
              : palette.surfaceVariant,
          disabledForegroundColor: loading ? foreground : palette.muted,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
            side: primary ? BorderSide.none : BorderSide(color: palette.line),
          ),
        ),
        child: loading
            ? Semantics(
                label: label,
                liveRegion: true,
                child: ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: foreground,
                    ),
                  ),
                ),
              )
            : Text(
                label,
                textAlign: TextAlign.center,
                style: nunito(17, AppWeights.extraBold),
              ),
      ),
    );
  }
}
