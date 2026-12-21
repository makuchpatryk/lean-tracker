import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../sync/sync.dart';
import '../ui/app_buttons.dart';
import '../ui/mascot.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import 'providers.dart';
import 'route_guard.dart';

/// Holding screen while the session is restored and the goals load: the mascot with bubbles rising behind
/// it. A failed load shows the error and a retry; the route guard leaves this screen as soon as the status
/// is known. With reduced motion on, everything stays still.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final failed = ref.watch(goalsStatusProvider) == GoalsStatus.unavailable;

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _BubblesPainter(
                color: palette.primary,
                animation: _motion,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                child: failed
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              l10n.errorNoConnection,
                              textAlign: TextAlign.center,
                              style: nunito(
                                16,
                                AppWeights.regular,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.gap),
                          PrimaryButton(
                            label: l10n.retry,
                            // The first pull may bring the goals; trying again repeats it.
                            onPressed: () =>
                                ref.read(syncEngineProvider)?.syncNow(),
                          ),
                        ],
                      )
                    : AnimatedBuilder(
                        animation: _motion,
                        builder: (context, child) => Transform.translate(
                          // One small bounce per cycle.
                          offset: Offset(
                            0,
                            -8 * math.sin(_motion.value * 2 * math.pi).abs(),
                          ),
                          child: child,
                        ),
                        child: Mascot(
                          size: 120,
                          semanticLabel: l10n.mascotLabel,
                          halo: false,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A fixed set of bubbles: each rises across the screen once per cycle, out of the bottom edge and back in
/// at the top, so the loop has no visible jump.
class _BubblesPainter extends CustomPainter {
  _BubblesPainter({required this.color, required this.animation})
    : super(repaint: animation);

  final Color color;
  final Animation<double> animation;

  /// Horizontal position (fraction of the width), radius in pixels and start offset in the cycle.
  static const _bubbles = [
    (x: 0.10, radius: 10.0, phase: 0.00),
    (x: 0.24, radius: 6.0, phase: 0.35),
    (x: 0.40, radius: 14.0, phase: 0.62),
    (x: 0.55, radius: 8.0, phase: 0.18),
    (x: 0.68, radius: 18.0, phase: 0.80),
    (x: 0.84, radius: 7.0, phase: 0.48),
    (x: 0.93, radius: 12.0, phase: 0.10),
    (x: 0.17, radius: 16.0, phase: 0.70),
    (x: 0.76, radius: 5.0, phase: 0.25),
    (x: 0.48, radius: 11.0, phase: 0.90),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.14);
    for (final bubble in _bubbles) {
      final p = (animation.value + bubble.phase) % 1.0;
      final y = size.height * (1.1 - p * 1.2);
      final x = size.width * bubble.x + math.sin(p * 2 * math.pi * 2) * 14;
      canvas.drawCircle(Offset(x, y), bubble.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_BubblesPainter oldDelegate) => oldDelegate.color != color;
}
