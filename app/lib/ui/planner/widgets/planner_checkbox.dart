import 'package:flutter/material.dart';

import '../theme/planner_theme.dart';

/// A large, tactile checkbox that marks a task done.
///
/// The box is 26 pixels, which is a target a finger hits without aiming. The
/// fill animates, so a completed task is visible at a glance. The colour is the
/// caller's, so a group or a priority colours the box.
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
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: value ? accent : Colors.transparent,
            borderRadius: BorderRadius.circular(plannerCheckboxRadius),
            border: Border.all(
              color: value ? accent : colors.hairline,
              width: value ? 0 : 1.5,
            ),
          ),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 120),
            opacity: value ? 1 : 0,
            child: Icon(
              Icons.check,
              size: size * 0.7,
              color: colors.onAccent,
            ),
          ),
        ),
      ),
    );
  }
}