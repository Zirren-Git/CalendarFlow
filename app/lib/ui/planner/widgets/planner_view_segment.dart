import 'package:flutter/material.dart';

import '../theme/planner_theme.dart';

/// One option of a [PlannerViewSegment].
class PlannerViewSegmentOption<T> {
  const PlannerViewSegmentOption({required this.value, required this.icon});

  /// The value this option selects.
  final T value;

  /// The glyph the option shows.
  final IconData icon;
}

/// A two-option segmented control with a pill knob that slides between them.
///
/// This is the iOS segmented control the design pass settled on: a soft wash
/// track, one card-coloured pill behind the selected option, and the pill
/// travelling on the shared spring. The control draws icons only, because the
/// app bar it lives in has no room for labels on a phone.
class PlannerViewSegment<T> extends StatelessWidget {
  const PlannerViewSegment({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.semanticsLabel,
  });

  /// The options, in the order they draw. Exactly two are supported.
  final List<PlannerViewSegmentOption<T>> options;

  /// The selected option's value.
  final T selected;

  /// Reports the new value when an option is tapped.
  final ValueChanged<T> onChanged;

  /// The name read aloud by a screen reader.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final selectedIndex = options.indexWhere(
      (option) => option.value == selected,
    );
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;

    return Semantics(
      label: semanticsLabel,
      child: Container(
        height: 36,
        decoration: BoxDecoration(
          color: colors.hairline.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(plannerPillRadius),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final half = constraints.maxWidth / 2;
            return Stack(
              children: [
                // The sliding knob. It travels on X with the spring, and the
                // width is one half of the track minus the inner padding.
                AnimatedPositioned(
                  duration: plannerSelectionDuration,
                  curve: plannerSpring,
                  left: plannerSpaceXs / 2 + safeIndex * half,
                  top: plannerSpaceXs / 2,
                  bottom: plannerSpaceXs / 2,
                  width: half - plannerSpaceXs,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(plannerPillRadius),
                      boxShadow: plannerShadows(
                        colors.shadow,
                        lifted: true,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var index = 0; index < options.length; index++)
                      Expanded(
                        child: _SegmentOption(
                          icon: options[index].icon,
                          selected: index == safeIndex,
                          onTap: () => onChanged(options[index].value),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One tappable option of the segment.
class _SegmentOption extends StatelessWidget {
  const _SegmentOption({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: Icon(icon, size: 18, color: selected ? colors.text : colors.textMuted),
      ),
    );
  }
}