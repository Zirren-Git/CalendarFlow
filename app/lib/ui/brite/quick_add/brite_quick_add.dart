import 'package:flutter/material.dart';

import '../theme/brite_theme.dart';
import '../theme/brite_labels.dart';
import '../widgets/brite_property_pill.dart';

/// The kind of item the quick-add sheet makes.
enum BriteQuickAddKind { task, event, note }

/// One choice offered in the quick-add sheet.
///
/// A group, a Place and a Person are all the same shape to the sheet: an
/// identifier, a label, and the pastel the caller wants it drawn in.
class BriteQuickAddOption {
  const BriteQuickAddOption({
    required this.id,
    required this.label,
    this.color,
  });

  /// The identifier the caller stores. An empty identifier means "none".
  final String id;

  /// The short text the pill shows.
  final String label;

  /// The pastel wash of the pill. Null uses the default accent.
  final Color? color;
}

/// What the user filled into the quick-add sheet.
///
/// The sheet holds the draft and returns it. The screen that opened the sheet
/// writes the draft, so the sheet never touches a cubit or a database and stays
/// testable on its own.
class BriteQuickAddDraft {
  const BriteQuickAddDraft({
    required this.title,
    required this.kind,
    this.date,
    this.notes = '',
    this.group,
    this.place,
    this.person,
  });

  /// The title the user typed.
  final String title;

  /// The item type the user picked.
  final BriteQuickAddKind kind;

  /// The date the item is due on, or null for an undated task.
  final DateTime? date;

  /// Free text kept in the item's note field.
  final String notes;

  /// The chosen group, or null when none is picked.
  final BriteQuickAddOption? group;

  /// The chosen Place, or null when none is picked.
  final BriteQuickAddOption? place;

  /// The chosen Person, or null when none is picked.
  final BriteQuickAddOption? person;

  /// Whether the draft carries enough to write.
  ///
  /// A blank title is the only thing that stops a write, because the title is
  /// the one field every one of the three types always has.
  bool get isValid => title.trim().isNotEmpty;
}

/// Opens the quick-add sheet and returns what the user filled in.
///
/// The result is null when the user dismisses the sheet without saving, so the
/// caller treats null as "no write".
Future<BriteQuickAddDraft?> showBriteQuickAddSheet(
  BuildContext context, {
  BriteQuickAddKind initialKind = BriteQuickAddKind.task,
  List<BriteQuickAddOption> groups = const [],
  List<BriteQuickAddOption> places = const [],
  List<BriteQuickAddOption> people = const [],
  BriteLabels labels = const BriteLabels(),
}) => showModalBottomSheet<BriteQuickAddDraft>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => BriteQuickAddSheet(
    initialKind: initialKind,
    groups: groups,
    places: places,
    people: people,
    labels: labels,
  ),
);

/// The fast creation sheet: a title, a type toggle, and inline property pills.
///
/// Every choice the sheet offers is a pill on one screen, so a user never walks
/// through a multi-step form. The sheet holds no state of its own beyond the
/// draft, so it opens and closes without a rebuild of the caller.
class BriteQuickAddSheet extends StatefulWidget {
  const BriteQuickAddSheet({
    super.key,
    this.initialKind = BriteQuickAddKind.task,
    this.groups = const [],
    this.places = const [],
    this.people = const [],
    this.onSubmit,
    this.labels = const BriteLabels(),
  });

  /// The type the sheet opens on.
  final BriteQuickAddKind initialKind;

  /// The groups the user may pick from.
  final List<BriteQuickAddOption> groups;

  /// The Places the user may pick from.
  final List<BriteQuickAddOption> places;

  /// The People the user may pick from.
  final List<BriteQuickAddOption> people;

  /// Receives the draft when the sheet is used outside a navigation stack.
  ///
  /// A screen that embeds the sheet instead of popping it reads the draft from
  /// this callback.
  final ValueChanged<BriteQuickAddDraft>? onSubmit;

  /// The strings the sheet draws.
  final BriteLabels labels;

  @override
  State<BriteQuickAddSheet> createState() => _BriteQuickAddSheetState();
}

class _BriteQuickAddSheetState extends State<BriteQuickAddSheet> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  late BriteQuickAddKind _kind;
  DateTime? _date;
  BriteQuickAddOption? _group;
  BriteQuickAddOption? _place;
  BriteQuickAddOption? _person;

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  BriteQuickAddDraft get _draft => BriteQuickAddDraft(
    title: _titleController.text,
    kind: _kind,
    date: _date,
    notes: _notesController.text,
    group: _group,
    place: _place,
    person: _person,
  );

  void _submit() {
    final draft = _draft;
    if (!draft.isValid) return;
    widget.onSubmit?.call(draft);
    Navigator.of(context).pop(draft);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() => _date = DateTime(picked.year, picked.month, picked.day));
  }

  /// Asks which of the options the user means, one list at a time.
  ///
  /// A pill opens this chooser. The chooser is a dialog rather than a second
  /// page, because the sheet must stay the only thing the user is filling in.
  Future<void> _pickOption({
    required String label,
    required List<BriteQuickAddOption> options,
    required ValueChanged<BriteQuickAddOption?> onPicked,
  }) async {
    if (options.isEmpty) return;
    final chosen = await showDialog<BriteQuickAddOption>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(label),
        children: [
          for (final option in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(option),
              child: Text(option.label),
            ),
        ],
      ),
    );
    setState(() => onPicked(chosen));
  }

  @override
  Widget build(BuildContext context) {
    final colors = briteColorsOf(context);

    return Padding(
      padding: EdgeInsets.only(
        left: briteSpaceL,
        right: briteSpaceL,
        bottom: MediaQuery.viewInsetsOf(context).bottom + briteSpaceL,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            style: Theme.of(context).textTheme.titleMedium,
            decoration: InputDecoration(
              hintText: widget.labels.titleHint,
              border: InputBorder.none,
            ),
          ),
          const SizedBox(height: briteSpaceM),
          SegmentedButton<BriteQuickAddKind>(
            segments: [
              ButtonSegment(
                value: BriteQuickAddKind.task,
                label: Text(widget.labels.task),
                icon: Icon(Icons.check_box_outlined),
              ),
              ButtonSegment(
                value: BriteQuickAddKind.event,
                label: Text(widget.labels.event),
                icon: Icon(Icons.event_outlined),
              ),
              ButtonSegment(
                value: BriteQuickAddKind.note,
                label: Text(widget.labels.note),
                icon: Icon(Icons.sticky_note_2_outlined),
              ),
            ],
            selected: <BriteQuickAddKind>{_kind},
            onSelectionChanged: (selection) =>
                setState(() => _kind = selection.first),
          ),
          const SizedBox(height: briteSpaceM),
          Wrap(
            spacing: briteSpaceS,
            runSpacing: briteSpaceS,
            children: [
              BritePropertyPill(
                label: _date == null
                    ? widget.labels.date
                    : MaterialLocalizations.of(context).formatShortDate(_date!),
                icon: Icons.calendar_today_outlined,
                color: colors.peach,
                selected: _date != null,
                onTap: _pickDate,
              ),
              if (widget.groups.isNotEmpty)
                BritePropertyPill(
                  label: _group?.label ?? widget.labels.group,
                  icon: Icons.folder_outlined,
                  color: colors.lavender,
                  selected: _group != null,
                  onTap: () => _pickOption(
                    label: widget.labels.group,
                    options: widget.groups,
                    onPicked: (value) => _group = value,
                  ),
                ),
              if (widget.places.isNotEmpty)
                BritePropertyPill(
                  label: _place?.label ?? widget.labels.place,
                  icon: Icons.place_outlined,
                  color: colors.mint,
                  selected: _place != null,
                  onTap: () => _pickOption(
                    label: widget.labels.place,
                    options: widget.places,
                    onPicked: (value) => _place = value,
                  ),
                ),
              if (widget.people.isNotEmpty)
                BritePropertyPill(
                  label: _person?.label ?? widget.labels.person,
                  icon: Icons.person_outline,
                  color: colors.sky,
                  selected: _person != null,
                  onTap: () => _pickOption(
                    label: widget.labels.person,
                    options: widget.people,
                    onPicked: (value) => _person = value,
                  ),
                ),
            ],
          ),
          const SizedBox(height: briteSpaceM),
          TextField(
            controller: _notesController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: widget.labels.notes,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: briteSpaceL),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(widget.labels.cancel),
                ),
              ),
              const SizedBox(width: briteSpaceS),
              Expanded(
                child: FilledButton(
                  onPressed: _submit,
                  child: Text(widget.labels.add),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
