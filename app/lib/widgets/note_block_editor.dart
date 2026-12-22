import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The kinds of block the note canvas understands.
enum NoteBlockKind { paragraph, heading1, heading2, bullet }

/// One block of the canvas: its kind and its text.
class NoteBlock {
  const NoteBlock({required this.kind, required this.text});

  final NoteBlockKind kind;
  final String text;

  NoteBlock copyWith({NoteBlockKind? kind, String? text}) =>
      NoteBlock(kind: kind ?? this.kind, text: text ?? this.text);
}

/// The markdown prefix a block kind writes out.
String blockPrefix(NoteBlockKind kind) => switch (kind) {
  NoteBlockKind.heading1 => '# ',
  NoteBlockKind.heading2 => '## ',
  NoteBlockKind.bullet => '- ',
  NoteBlockKind.paragraph => '',
};

/// Reads stored markdown into blocks. An empty note is one empty paragraph, so
/// the canvas always has a line to type on.
List<NoteBlock> parseBlocks(String source) {
  if (source.trim().isEmpty) {
    return const <NoteBlock>[
      NoteBlock(kind: NoteBlockKind.paragraph, text: ''),
    ];
  }
  return <NoteBlock>[
    for (final line in source.split('\n'))
      if (line.startsWith('## '))
        NoteBlock(kind: NoteBlockKind.heading2, text: line.substring(3))
      else if (line.startsWith('# '))
        NoteBlock(kind: NoteBlockKind.heading1, text: line.substring(2))
      else if (line.startsWith('- '))
        NoteBlock(kind: NoteBlockKind.bullet, text: line.substring(2))
      else
        NoteBlock(kind: NoteBlockKind.paragraph, text: line),
  ];
}

/// Writes blocks back as markdown.
String serializeBlocks(List<NoteBlock> blocks) => blocks
    .map((block) => '${blockPrefix(block.kind)}${block.text}')
    .join('\n');

/// A distraction-free writing canvas: one line per block, a toolbar that
/// appears only while text is selected, and slash commands that turn the line
/// being typed into a heading or a bullet.
class NoteBlockEditor extends StatefulWidget {
  const NoteBlockEditor({
    super.key,
    required this.initial,
    required this.onChanged,
    this.placeholder = '',
  });

  final String initial;
  final ValueChanged<String> onChanged;
  final String placeholder;

  @override
  State<NoteBlockEditor> createState() => _NoteBlockEditorState();
}

class _NoteBlockEditorState extends State<NoteBlockEditor> {
  late final List<NoteBlock> _blocks;

  @override
  void initState() {
    super.initState();
    _blocks = parseBlocks(widget.initial);
  }
  final Map<int, TextEditingController> _controllers = <int, TextEditingController>{};
  int? _selectedBlock;
  bool _selectionActive = false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(int index) =>
      _controllers.putIfAbsent(index, () {
        final controller = TextEditingController(text: _blocks[index].text);
        controller.addListener(() {
          final text = controller.text;
          setState(() => _blocks[index] = _blocks[index].copyWith(text: text));
          widget.onChanged(serializeBlocks(_blocks));
        });
        return controller;
      });

  void _setType(int index, NoteBlockKind kind) {
    setState(() => _blocks[index] = _blocks[index].copyWith(kind: kind));
    widget.onChanged(serializeBlocks(_blocks));
  }

  /// Strips the slash that opened the menu and turns the line into [kind].
  void _applySlash(int index, NoteBlockKind kind) {
    final text = _blocks[index].text.replaceFirst('/', '').trimLeft();
    setState(() => _blocks[index] = NoteBlock(kind: kind, text: text));
    _controllerFor(index).text = text;
    widget.onChanged(serializeBlocks(_blocks));
  }

  /// Wraps the selected text in [mark], or converts the block when [mark] is
  /// null and [kind] names the block type instead.
  void _toolbarAction(int index, {String? mark, NoteBlockKind? kind}) {
    if (kind != null) {
      _setType(index, kind);
      return;
    }
    final controller = _controllerFor(index);
    final selection = controller.selection;
    final text = controller.text;
    final start = selection.baseOffset < 0 ? text.length : selection.baseOffset;
    final end = selection.extentOffset < 0 ? text.length : selection.extentOffset;
    final wrapped = '${text.substring(0, start)}$mark${text.substring(start, end)}$mark${text.substring(end)}';
    controller.value = TextEditingValue(
      text: wrapped,
      selection: TextSelection.collapsed(offset: end + (mark?.length ?? 0)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: _selectionActive && _selectedBlock != null
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      _ToolbarButton(
                        icon: Icons.format_bold,
                        tooltip: 'Bold',
                        onPressed: () =>
                            _toolbarAction(_selectedBlock!, mark: '**'),
                      ),
                      _ToolbarButton(
                        icon: Icons.format_italic,
                        tooltip: 'Italic',
                        onPressed: () =>
                            _toolbarAction(_selectedBlock!, mark: '*'),
                      ),
                      _ToolbarButton(
                        icon: Icons.title,
                        tooltip: 'Heading',
                        onPressed: () =>
                            _toolbarAction(_selectedBlock!, kind: NoteBlockKind.heading1),
                      ),
                      _ToolbarButton(
                        icon: Icons.text_fields,
                        tooltip: 'Subheading',
                        onPressed: () =>
                            _toolbarAction(_selectedBlock!, kind: NoteBlockKind.heading2),
                      ),
                      _ToolbarButton(
                        icon: Icons.format_list_bulleted,
                        tooltip: 'Bullet',
                        onPressed: () =>
                            _toolbarAction(_selectedBlock!, kind: NoteBlockKind.bullet),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        for (final (index, block) in _blocks.indexed)
          _BlockRow(
            key: ValueKey<int>(index),
            block: block,
            controller: _controllerFor(index),
            placeholder: index == 0 ? widget.placeholder : '',
            onSelection: (active) {
              setState(() {
                _selectedBlock = index;
                _selectionActive = active;
              });
            },
            onSlashPick: (kind) => _applySlash(index, kind),
          ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () {
            setState(() => _blocks.add(const NoteBlock(kind: NoteBlockKind.paragraph, text: '')));
            widget.onChanged(serializeBlocks(_blocks));
          },
          icon: const PhosphorIcon(PhosphorIconsLight.plus, size: 16),
          label: const Text('Add block'),
        ),
      ],
    );
  }
}

/// One line of the canvas: its kind indicator, its field and the slash menu.
class _BlockRow extends StatefulWidget {
  const _BlockRow({
    super.key,
    required this.block,
    required this.controller,
    required this.placeholder,
    required this.onSelection,
    required this.onSlashPick,
  });

  final NoteBlock block;
  final TextEditingController controller;
  final String placeholder;
  final ValueChanged<bool> onSelection;
  final ValueChanged<NoteBlockKind> onSlashPick;

  @override
  State<_BlockRow> createState() => _BlockRowState();
}

class _BlockRowState extends State<_BlockRow> {

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_watchSelection);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_watchSelection);
    super.dispose();
  }

  void _watchSelection() {
    final value = widget.controller.value;
    final active = value.selection.baseOffset >= 0 &&
        value.selection.extentOffset > value.selection.baseOffset;
    widget.onSelection(active);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final slashOpen =
        widget.block.kind == NoteBlockKind.paragraph &&
        widget.controller.text.startsWith('/');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: Icon(
                  switch (widget.block.kind) {
                    NoteBlockKind.heading1 => Icons.text_fields,
                    NoteBlockKind.heading2 => Icons.title,
                    NoteBlockKind.bullet => Icons.circle,
                    NoteBlockKind.paragraph => Icons.subdirectory_arrow_right,
                  },
                  key: ValueKey<NoteBlockKind>(widget.block.kind),
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: widget.controller,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: widget.placeholder,
                ),
                style: switch (widget.block.kind) {
                  NoteBlockKind.heading1 => theme.textTheme.titleLarge,
                  NoteBlockKind.heading2 => theme.textTheme.titleMedium,
                  NoteBlockKind.bullet => theme.textTheme.bodyMedium,
                  NoteBlockKind.paragraph => theme.textTheme.bodyMedium,
                },
                onChanged: (_) => setState(() {}),
                onTap: () => widget.onSelection(false),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 120),
          child: slashOpen
              ? Padding(
                  padding: const EdgeInsets.only(left: 28, bottom: 4),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('Heading'),
                        onPressed: () =>
                            widget.onSlashPick(NoteBlockKind.heading1),
                      ),
                      ActionChip(
                        label: const Text('Subheading'),
                        onPressed: () =>
                            widget.onSlashPick(NoteBlockKind.heading2),
                      ),
                      ActionChip(
                        label: const Text('Bullet'),
                        onPressed: () => widget.onSlashPick(NoteBlockKind.bullet),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// One button of the selection toolbar.
class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: PhosphorIcon(icon, size: 16),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
