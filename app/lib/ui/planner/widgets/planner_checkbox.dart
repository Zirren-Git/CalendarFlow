import 'package:flutter/material.dart';

import '../theme/planner_theme.dart';
import 'planner_press.dart';

/// A large, tactile checkbox that marks a task done.
///
/// The box is 26 pixels, which is a target a finger hits without aiming. The
/// fill and the edge animate on the shared spring, the tick pops in on the
/// spring when the box is checked, and the whole box scales down while a
/// finger holds it. The colour is the caller's, so a group or a priority
/// colours the box.
class PlannerCheckbox extends StatelessWidget {
  const PlannerCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.color,
    this.size = 26,
    this.semanticLabel,
  });

  /// Whether the task is done.
  final bool value;

  /// Reports the new value, or null for a read-only box.
  final ValueChanged<bool>? onChanged;

  /// The fill colour of a checked box, and the wash of an unchecked one.
  final Color? color;

  /// The edge of the box.
  final double size;

  /// The name read aloud by a screen reader.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final accent = color ?? colors.accent;

    return Semantics(
      label: semanticLabel,
      checked: value,
      button: true,
      child: PlannerPress(
        // Toggling a box changes a value, so the press fires the selection
        // tick like every other value control in the app.
        haptic: onChanged != null,
        child: GestureDetector(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: TweenAnimationBuilder<double>(
            // The tween follows the value, so the fill and the edge travel on
            // the one spring the rest of the app uses.
            tween: Tween<double>(begin: 0, end: value ? 1 : 0),
            duration: plannerSelectionDuration,
            curve: plannerSpring,
            builder: (context, raw, _) {
              // The spring overshoots past one on the way in. The fill may
              // extrapolate, which reads as a brief brighter beat, but the
              // border width and the tick scale are clamped, because a
              // negative border width and a negative scale are not paints.
              final fill = raw.clamp(0.0, 1.2);
              final edge = raw.clamp(0.0, 1.0);
              return Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: Color.lerp(Colors.transparent, accent, fill),
                  borderRadius: BorderRadius.circular(plannerCheckboxRadius),
                  border: Border.all(
                    color: Color.lerp(colors.hairline, accent, edge)!,
                    width: 1.5 * (1 - edge),
                  ),
                ),
                child: Transform.scale(
                  // The tick pops in on the spring and shrinks back out
                  // without the overshoot, so unchecking never looks like a
                  // double bounce.
                  scale: edge,
                  child: Icon(
                    Icons.check,
                    size: size * 0.7,
                    color: colors.onAccent,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}