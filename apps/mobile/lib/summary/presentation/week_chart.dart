import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/week_summary.dart';

/// Bar chart of the 7 days (UF-005): one bar per day, a dashed line at the kcal goal. A bar above the goal
/// takes [overGoalColor]; a day without entries is a bar of height zero (BR-015). The chart is a picture:
/// the widget around it carries the semantics.
class WeekChart extends StatelessWidget {
  const WeekChart({
    required this.days,
    required this.goalKcal,
    required this.barColor,
    required this.overGoalColor,
    required this.lineColor,
    this.height = 160,
    super.key,
  });

  final List<DaySummary> days;
  final int goalKcal;
  final Color barColor;
  final Color overGoalColor;
  final Color lineColor;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(
      painter: WeekChartPainter(
        days: days,
        goalKcal: goalKcal,
        barColor: barColor,
        overGoalColor: overGoalColor,
        lineColor: lineColor,
      ),
    ),
  );
}

/// Draws the bars and the goal line of [WeekChart].
class WeekChartPainter extends CustomPainter {
  WeekChartPainter({
    required this.days,
    required this.goalKcal,
    required this.barColor,
    required this.overGoalColor,
    required this.lineColor,
  });

  final List<DaySummary> days;
  final int goalKcal;
  final Color barColor;
  final Color overGoalColor;
  final Color lineColor;

  /// The kcal at the top of the chart: the tallest of the goal and the bars, at least 1 so an empty week
  /// never divides by zero.
  static double scaleMax(List<DaySummary> days, int goalKcal) {
    final tallest = days.fold(0.0, (top, day) => math.max(top, day.kcal));
    return math.max(1, math.max(tallest, goalKcal.toDouble()));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;
    final top = scaleMax(days, goalKcal);
    final slot = size.width / days.length;
    final barWidth = slot * 0.56;

    for (final (index, day) in days.indexed) {
      final barHeight = day.kcal / top * size.height;
      if (barHeight <= 0) continue;
      final left = index * slot + (slot - barWidth) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, size.height - barHeight, barWidth, barHeight),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        ),
        Paint()..color = day.kcal > goalKcal ? overGoalColor : barColor,
      );
    }

    final lineY = size.height - goalKcal / top * size.height;
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 1.5;
    const dash = 6.0;
    const gap = 4.0;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, lineY),
        Offset(math.min(x + dash, size.width), lineY),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(WeekChartPainter old) =>
      old.days != days ||
      old.goalKcal != goalKcal ||
      old.barColor != barColor ||
      old.overGoalColor != overGoalColor ||
      old.lineColor != lineColor;
}
