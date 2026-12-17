import 'package:flow/ui/brite/shell/brite_hub_module.dart';
import 'package:flow/ui/brite/theme/brite_theme.dart';
import 'package:flutter/material.dart';
import '../theme/brite_labels.dart';

/// Opens the dialog that toggles module visibility and reorders cards.
///
/// The dialog returns the new customization, or null when the user backs out,
/// so the caller treats null as "no change" and writes nothing.
Future<BriteHubCustomization?> showBriteHubCustomizeDialog(
  BuildContext context, {
  required BriteHubCustomization current,
  Map<BriteHubModule, String> titles = const <BriteHubModule, String>{},
  String title = 'Customize hub',
  BriteLabels labels = const BriteLabels(),
}) => showDialog<BriteHubCustomization>(
  context: context,
  builder: (context) => BriteHubCustomizeDialog(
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
class BriteHubCustomizeDialog extends StatefulWidget {
  const BriteHubCustomizeDialog({
    super.key,
    this.initial = const BriteHubCustomization(),
    this.titles = const <BriteHubModule, String>{},
    this.title = 'Customize hub',
    this.labels = const BriteLabels(),
  });

  /// The customization the hub opens with.
  final BriteHubCustomization initial;

  /// The module titles, from the caller's localisation.
  final Map<BriteHubModule, String> titles;

  final String title;

  /// The strings the dialog draws.
  final BriteLabels labels;

  @override
  State<BriteHubCustomizeDialog> createState() =>
      _BriteHubCustomizeDialogState();
}

class _BriteHubCustomizeDialogState extends State<BriteHubCustomizeDialog> {
  late BriteHubCustomization _current = widget.initial;

  void _move(BriteHubModule module, int delta) {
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
    final colors = briteColorsOf(context);

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: briteInspectorWidth,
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
          onPressed: () => Navigator.of(context).pop(const BriteHubCustomization()),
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

  final BriteHubModule module;
  final String title;

  final bool visible;
  /// The strings the row draws.
  final BriteLabels labels;
  final int index;
  final int last;
  final ValueChanged<bool> onToggle;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final colors = briteColorsOf(context);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        title,
        style: TextStyle(
          color: colors.text,
          // A hidden row is dimmed, because the row is still a way back to a
          // module the user took off the hub.
          decoration: visible ? TextDecoration.none : TextDecoration.none,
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
