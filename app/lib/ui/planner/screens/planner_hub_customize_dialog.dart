import 'package:flow/ui/planner/shell/planner_hub_module.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter/material.dart';
import '../theme/planner_labels.dart';

/// Opens the dialog that toggles module visibility and reorders cards.
///
/// The dialog returns the new customization, or null when the user backs out,
/// so the caller treats null as "no change" and writes nothing.
Future<PlannerHubCustomization?> showPlannerHubCustomizeDialog(
  BuildContext context, {
  required PlannerHubCustomization current,
  Map<PlannerHubModule, String> titles = const <PlannerHubModule, String>{},
  String title = 'Customize hub',
  PlannerLabels labels = const PlannerLabels(),
}) => showDialog<PlannerHubCustomization>(
  context: context,
  builder: (context) => PlannerHubCustomizeDialog(
    initial: current,
    titles: titles,
    title: title,
    labels: labels,
  ),
);

/// The dialog the user changes the hub from.
///
/// A row is one module. The row carries the module's name, a switch that hides
/// or shows it, and an up and a down arrow that move it. A hidden module keeps
/// its row, so the user can bring it back without a second screen.
class PlannerHubCustomizeDialog extends StatefulWidget {
  const PlannerHubCustomizeDialog({
    super.key,
    this.initial = const PlannerHubCustomization(),
    this.titles = const <PlannerHubModule, String>{},
    this.title = 'Customize hub',
    this.labels = const PlannerLabels(),
  });

  /// The customization the hub opens with.
  final PlannerHubCustomization initial;

  /// The module titles, from the caller's localisation.
  final Map<PlannerHubModule, String> titles;

  final String title;

  /// The strings the dialog draws.
  final PlannerLabels labels;

  @override
  State<PlannerHubCustomizeDialog> createState() =>
      _PlannerHubCustomizeDialogState();
}

class _PlannerHubCustomizeDialogState extends State<PlannerHubCustomizeDialog> {
  late PlannerHubCustomization _current = widget.initial;

  void _move(PlannerHubModule module, int delta) {
    // The index is taken among the visible modules only, because a hidden
    // module has no place on the hub to move away from.
    final index = _current.visible.indexOf(module);
    if (index < 0) return;
    setState(() {
      _current = _current.withReordered(module, index + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: plannerInspectorWidth,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final module in _current.all)
              _CustomizeRow(
                module: module,
                title: widget.titles[module] ?? module.name,
                visible: _current.isVisible(module),
                index: _current.visible.indexOf(module),
                last: _current.visible.length - 1,
                onToggle: (shown) => setState(() {
                  _current = shown
                      ? _current.withShown(module)
                      : _current.withHidden(module);
                }),
                onMoveUp: () => _move(module, -1),
                onMoveDown: () => _move(module, 1),
                labels: widget.labels,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.labels.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(const PlannerHubCustomization()),
          child: Text(widget.labels.reset),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_current),
          child: Text(widget.labels.save),
        ),
      ],
      backgroundColor: colors.card,
    );
  }
}

/// One module in the customization dialog.
class _CustomizeRow extends StatelessWidget {
  const _CustomizeRow({
    required this.module,
    required this.title,
    required this.visible,
    required this.index,
    required this.last,
    required this.labels,
    required this.onToggle,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final PlannerHubModule module;
  final String title;

  final bool visible;
  /// The strings the row draws.
  final PlannerLabels labels;
  final int index;
  final int last;
  final ValueChanged<bool> onToggle;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        title,
        style: TextStyle(
          // A hidden row is dimmed, because the row is still a way back to a
          // module the user took off the hub.
          color: visible ? colors.text : colors.textMuted,
        ),
      ),
      subtitle: visible
          ? null
          : Text(
              labels.hidden, style: TextStyle(color: colors.textMuted)),
      leading: Switch(
        value: visible,
        onChanged: onToggle,
      ),
      trailing: visible
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  tooltip: labels.moveUp,
                  onPressed: index <= 0 ? null : onMoveUp,
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_downward, size: 18),
                  tooltip: labels.moveDown,
                  onPressed: index >= last ? null : onMoveDown,
                ),
              ],
            )
          : null,
    );
  }
}
