import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';

/// Paints a translucent, blurred surface behind [child].
///
/// This is the frosted glass behind a rail, a bottom bar or the quick-input
/// bar. The frosted layer is painted first and fills the widget, then [child]
/// sits on top of it, so a bar keeps its own content and layout untouched.
///
/// The blur costs GPU time. When the device cannot carry it,
/// [PlannerVibrancyGuard] turns it off and the bar keeps the same translucent
/// colour, so the bar still reads as a separate layer without the cost.
class PlannerVibrancy extends StatelessWidget {
  const PlannerVibrancy({
    super.key,
    required this.child,
    this.blur = true,
    this.sigma = plannerVibrancySigma,
  });

  /// The content that sits on the frosted surface.
  final Widget child;

  /// Whether this surface wants the blur at all.
  final bool blur;

  /// The blur radius, in logical pixels.
  final double sigma;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    return ValueListenableBuilder<bool>(
      valueListenable: PlannerVibrancyGuard.enabled,
      builder: (context, blurAllowed, _) {
        PlannerVibrancyGuard.watch();
        return Stack(
          children: [
            // The frosted layer. It fills the bar and is painted before the
            // content, so the content never has to know the blur is there.
            Positioned.fill(
              child: blur && blurAllowed
                  ? ClipRect(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(
                          sigmaX: sigma,
                          sigmaY: sigma,
                        ),
                        child: ColoredBox(color: colors.vibrant),
                      ),
                    )
                  : ColoredBox(color: colors.vibrant),
            ),
            child,
          ],
        );
      },
    );
  }
}

/// Turns the frosted blur off when the device cannot carry it.
///
/// The guard samples raster frame times. When the average stays above the
/// budget it sets [enabled] to false once, and every [PlannerVibrancy]
/// rebuilds without its backdrop filter. The measurement is a best-effort
/// guard only: it never changes a colour a token set asked for, and it runs
/// after frames are produced, so a widget test with no raster work never
/// trips it.
class PlannerVibrancyGuard {
  const PlannerVibrancyGuard._();

  /// Whether the blur is allowed. Frosted surfaces listen to this.
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);

  /// Raster microseconds per frame above which the blur is turned off.
  static const int _budgetMicros = 20000;

  /// How many frames are sampled before a decision is made.
  static const int _sampleSize = 40;

  static int _sampled = 0;
  static int _micros = 0;
  static bool _watching = false;

  /// Starts sampling once, the first time a frosted surface is built.
  static void watch() {
    if (_watching || !enabled.value) return;
    _watching = true;
    SchedulerBinding.instance.addTimingsCallback((timings) {
      if (!enabled.value) return;
      for (final timing in timings) {
        _micros += timing.rasterDuration.inMicroseconds;
        _sampled += 1;
      }
      if (_sampled < _sampleSize) return;
      final average = _micros / _sampled;
      _sampled = 0;
      _micros = 0;
      if (average > _budgetMicros) {
        // One decision per run. Turning the blur back on would measure again
        // and risk a visible flip-flop on a device near the threshold.
        enabled.value = false;
      }
    });
  }
}