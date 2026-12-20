import 'package:flutter/material.dart';

import '../theme/planner_theme.dart';

/// A compact chip that carries one property of an item.
///
/// A pill shows a glyph and a short label, such as a date, a time, a group, a
/// Place or a Person. The pill is the only way a property is drawn in the hub,
/// so a screen never writes its own label styling.
class PlannerPropertyPill extends StatelessWidget {
  const PlannerPropertyPill({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.onTap,
    this.selected = false,
  });

  /// The property text, kept short by the caller.
  final String label;

  /// The glyph shown before the label.
  final IconData? icon;

  /// The pastel wash of the pill, and the colour of its label.
  final Color? color;

  /// Makes the pill tappable, for example to change a date.
  final VoidCallback? onTap;

  /// Marks a pill as the active value of a choice.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final accent = color ?? colors.lavender;
    final theme = Theme.of(context);

    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: plannerWash(accent, alpha: selected ? 0.34 : 0.16),
        borderRadius: BorderRadius.circular(plannerChipRadius),
        border: Border.all(color: selected ? accent : colors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: colors.text),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.text,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(plannerChipRadius),
      child: pill,
    );
  }
}