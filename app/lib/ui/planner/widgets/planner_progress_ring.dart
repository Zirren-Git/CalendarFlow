import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/planner_theme.dart';

/// A circular ring that shows how much of the day is done.
///
/// The ring is the headline of the day overview, so the sweep animates when the
/// value changes. The sweep is a gradient between two pastel accents, which is
/// what makes a full ring read as finished rather than as a different colour.
class PlannerProgressRing extends StatelessWidget {
  const PlannerProgressRing({
    super.key,
    required this.progress,
    this.size = 96,
    this.strokeWidth = 10,
    this.accent,
    this.label,
    this.sublabel,
  });

  /// How much is done, from 0 to 1.
  ///
  /// A value outside the range is clamped, because a count that goes backwards
  /// must not draw a ring that runs the wrong way round.
  final double progress;

  /// The outer edge of the ring.
  final double size;

  /// The thickness of the sweep.
  final double strokeWidth;

  /// The colour the sweep ends in. The sweep starts one accent along.
  final Color? accent;

  /// The number the ring carries in its middle.
  final String? label;

  /// A line under [label], such as the unit the number counts.
  final String? sublabel;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final theme = Theme.of(context);
    final accent = this.accent ?? colors.accent;
    final clamped = progress.clamp(0.0, 1.0);
    // The track is the hairline colour, so an empty ring still reads as a ring
    // rather than as nothing at all.
    final track = colors.hairline;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => CustomPaint(
              size: Size.square(size),
              painter: PlannerRingPainter(
                progress: value,
                strokeWidth: strokeWidth,
                track: track,
                sweep: <Color>[colors.mint, accent],
              ),
            ),
          ),
          if (label != null || sublabel != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (label != null)
                  Text(
                    label!,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (sublabel != null)
                  Text(
                    sublabel!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Paints the track and the animated sweep of a [PlannerProgressRing].
///
/// A painter rather than a [CircularProgressIndicator], because the sweep is a
/// gradient and the stock indicator cannot draw one.
class PlannerRingPainter extends CustomPainter {
  const PlannerRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.track,
    required this.sweep,
  });

  /// How much of the ring the sweep covers, from 0 to 1.
  final double progress;

  /// The thickness the caller asked for.
  final double strokeWidth;

  /// The colour of the ring behind the sweep.
  final Color track;

  /// The gradient the sweep is drawn in, first colour to last.
  final List<Color> sweep;

  @override
  void paint(Canvas canvas, Size size) {
    // The ring is drawn inside a square inset by half the stroke, so the
    // stroke's outer edge lands on the widget's edge.
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final area = Rect.fromCircle(center: center, radius: radius);

    // A hairline stays a hairline at two pixels, so a thin ring is given a
    // minimum rather than drawn as an invisible line.
    final width = math.max(strokeWidth, 2.0);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = track;
    canvas.drawArc(area, 0, math.pi * 2, false, trackPaint);

    if (progress <= 0) return;

    final gradient = SweepGradient(colors: sweep).createShader(area);
    final sweepPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..shader = gradient;
    // The sweep starts at twelve o'clock, because a ring that starts on the
    // right reads as a gauge rather than as a day filling up.
    canvas.drawArc(
      area,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      sweepPaint,
    );
  }

  @override
  bool shouldRepaint(PlannerRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.track != track;
}