import 'package:flutter/material.dart';

import '../theme/planner_labels.dart';
import '../theme/planner_theme.dart';

/// A rounded card that carries one module of the daily hub.
///
/// The card is the unit of the hub. It holds a title, an optional quick-action
/// The card is the unit of the hub. It holds a title, an optional quick-action
/// button, and the module's own content. The card draws a soft shadow and no
/// frame, which is what keeps a full hub quiet.
///
/// A collapse animates the height, so the modules below it never re-lay-out.
class PlannerModuleCard extends StatefulWidget {
  const PlannerModuleCard({
    super.key,
    required this.title,
    this.icon,
    this.leading,
    this.trailing,
    this.onAdd,
    required this.child,
    this.collapsible = true,
    this.initiallyCollapsed = false,
    this.accent,
    this.onCollapsedChanged,
    this.handle,
    this.onResize,
    this.resized = false,
    this.labels = const PlannerLabels(),
  });

  /// The module name, shown in the header.
  final String title;

  /// The glyph shown before the title.
  final IconData? icon;

  /// Replaces [icon] when a caller has a richer header object.
  final Widget? leading;

  /// Extra header content, shown after the title.
  final Widget? trailing;

  /// Draws the quick-action button when the module offers one.
  ///
  /// A null value removes the button, so a read-only module shows none.
  final VoidCallback? onAdd;

  /// The module body.
  final Widget child;

  /// Whether the user can collapse this module.
  final bool collapsible;

  /// The collapsed state the card opens in.
  final bool initiallyCollapsed;

  /// The pastel wash behind the header.
  ///
  /// Null means no wash, which leaves the header on the card surface.
  final Color? accent;

  /// Reports a collapse that the user made, so the hub can persist the state.
  final ValueChanged<bool>? onCollapsedChanged;

  /// The strings the header buttons show.
  final PlannerLabels labels;

  /// A drag handle in the header, supplied by the hub so a module can be
  /// rearranged by dragging it. Null leaves the header without one.
  final Widget? handle;

  /// Resizes the module between a column and the whole row. Null hides the
  /// control, which is what a read-only module gets.
  final VoidCallback? onResize;

  /// Whether the module currently takes the whole row.
  final bool resized;

  @override
  State<PlannerModuleCard> createState() => _PlannerModuleCardState();
}

class _PlannerModuleCardState extends State<PlannerModuleCard> {
  late bool _collapsed = widget.initiallyCollapsed;

  void _toggle() {
    setState(() => _collapsed = !_collapsed);
    widget.onCollapsedChanged?.call(_collapsed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final theme = Theme.of(context);

    // A Material of the transparency type, because the header buttons are
    // InkWells and an InkWell asserts a Material ancestor. Painting is left to
    // the container below it.
    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(plannerCardRadius),
          boxShadow: plannerShadows(colors.shadow),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                plannerSpaceL,
                plannerSpaceM,
                plannerSpaceS,
                plannerSpaceS,
              ),
              child: Row(
                children: [
                  if (widget.handle != null) ...[
                    widget.handle!,
                    const SizedBox(width: plannerSpaceS),
                  ],
                  if (widget.leading != null)
                    widget.leading!
                  else if (widget.icon != null)
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: plannerWash(
                          widget.accent ?? colors.lavender,
                          alpha: 0.22,
                        ),
                        borderRadius: BorderRadius.circular(plannerChipRadius),
                      ),
                      child: Icon(widget.icon, size: 16, color: colors.text),
                    ),
                  const SizedBox(width: plannerSpaceM),
                  Expanded(
                    child: Text(
                      widget.title,
                      // Module titles stay muted and small, so a page title
                      // outside the module always out-weighs them.
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: plannerModuleTitleSize,
                        color: colors.textMuted,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                  if (widget.trailing != null) widget.trailing!,
                  if (widget.onResize != null)
                    _CardAction(
                      tooltip: widget.resized
                          ? widget.labels.resize
                          : widget.labels.resizeWide,
                      onPressed: widget.onResize!,
                      icon: widget.resized
                          ? Icons.close_fullscreen
                          : Icons.open_in_full,
                    ),
                  if (widget.onAdd != null)
                    _CardAction(
                      tooltip: widget.labels.add,
                      onPressed: widget.onAdd!,
                      icon: Icons.add,
                    ),
                  if (widget.collapsible)
                    _CardAction(
                      tooltip: _collapsed
                          ? widget.labels.expand
                          : widget.labels.collapse,
                      onPressed: _toggle,
                      icon: _collapsed
                          ? Icons.keyboard_arrow_down
                          : Icons.keyboard_arrow_up,
                    ),
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              // The body leaves the tree while the card is collapsed, so a
              // collapsed module builds nothing. AnimatedCrossFade keeps the
              // hidden subtree alive, which spends a build on every update for a
              // module the user cannot see.
              child: _collapsed
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(
                        plannerSpaceL,
                        0,
                        plannerSpaceL,
                        plannerSpaceL,
                      ),
                      child: widget.child,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The header button of a module card.
///
/// A square target of 28 pixels is the smallest size a pointer hits without
/// aiming. A filled icon would compete with the title.
class _CardAction extends StatelessWidget {
  const _CardAction({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(plannerChipRadius),
        child: SizedBox(
          width: 28,
          height: 28,
          child: Center(child: Icon(icon, size: 18, color: colors.textMuted)),
        ),
      ),
    );
  }
}
