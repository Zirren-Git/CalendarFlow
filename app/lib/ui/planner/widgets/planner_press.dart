import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';

/// Scales [child] slightly down while a finger holds it, and springs back.
///
/// Press feedback is what makes a flat surface feel touchable. The wrapper
/// listens to raw pointer events instead of using a [GestureDetector], so it
/// never enters the gesture arena and never steals a tap from an [InkWell] or
/// another detector inside [child]. A pressed target scales to
/// [plannerPressScale] and back over [plannerPressDuration].
///
/// Set [haptic] to fire a selection tick when the press starts, for a control
/// that changes a value rather than opens something.
class PlannerPress extends StatefulWidget {
  const PlannerPress({
    super.key,
    required this.child,
    this.scale = plannerPressScale,
    this.haptic = false,
  });

  /// The control being pressed.
  final Widget child;

  /// How far the control scales down while held.
  final double scale;

  /// Whether a press fires a selection haptic.
  final bool haptic;

  @override
  State<PlannerPress> createState() => _PlannerPressState();
}

class _PlannerPressState extends State<PlannerPress> {
  /// The pointer that is pressing this control, or zero when none is.
  ///
  /// A control tracks one pointer, so a second finger cannot leave the control
  /// stuck at the pressed scale.
  int _pointer = 0;

  bool get _pressed => _pointer != 0;

  void _down(PointerDownEvent event) {
    if (_pointer != 0) return;
    setState(() => _pointer = event.pointer);
    if (widget.haptic) {
      // Fire and forget. A platform with no haptic motor returns a result that
      // nobody waits for, and a missing motor must never block a tap.
      HapticFeedback.selectionClick();
    }
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    setState(() => _pointer = 0);
  }

  @override
  Widget build(BuildContext context) {
    // A user who asked for reduced motion still gets the state change, but the
    // scale snaps instead of travelling.
    final animate = !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: animate ? plannerPressDuration : Duration.zero,
        curve: plannerSpring,
        child: widget.child,
      ),
    );
  }
}