import 'package:flutter/material.dart';

import '../theme/planner_theme.dart';
import '../theme/planner_labels.dart';
import '../widgets/planner_property_pill.dart';

/// The kind of item the quick-add sheet makes.
enum PlannerQuickAddKind { task, event, note }

/// One choice offered in the quick-add sheet.
///
/// A group, a Place and a Person are all the same shape to the sheet: an
/// identifier, a label, and the pastel the caller wants it drawn in.
class PlannerQuickAddOption {
  const PlannerQuickAddOption({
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
class PlannerQuickAddDraft {
  const PlannerQuickAddDraft({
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
  final PlannerQuickAddKind kind;

  /// The date the item is due on, or null for an undated task.
  final DateTime? date;

  /// Free text kept in the item's note field.
  final String notes;

  /// The chosen group, or null when none is picked.
  final PlannerQuickAddOption? group;

  /// The chosen Place, or null when none is picked.
  final PlannerQuickAddOption? place;

  /// The chosen Person, or null when none is picked.
  final PlannerQuickAddOption? person;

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
Future<PlannerQuickAddDraft?> showPlannerQuickAddSheet(
  BuildContext context, {
  PlannerQuickAddKind initialKind = PlannerQuickAddKind.task,
  List<PlannerQuickAddOption> groups = const [],
  List<PlannerQuickAddOption> places = const [],
  List<PlannerQuickAddOption> people = const [],
  PlannerLabels labels = const PlannerLabels(),
}) => showModalBottomSheet<PlannerQuickAddDraft>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => PlannerQuickAddSheet(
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
class PlannerQuickAddSheet extends StatefulWidget {
  const PlannerQuickAddSheet({
    super.key,
    this.initialKind = PlannerQuickAddKind.task,
    this.groups = const [],
    this.places = const [],
    this.people = const [],
    this.onSubmit,
    this.labels = const PlannerLabels(),
  });

  /// The type the sheet opens on.
  final PlannerQuickAddKind initialKind;

  /// The groups the user may pick from.
  final List<PlannerQuickAddOption> groups;

  /// The Places the user may pick from.
  final List<PlannerQuickAddOption> places;

  /// The People the user may pick from.
  final List<PlannerQuickAddOption> people;

  /// Receives the draft when the sheet is used outside a navigation stack.
  ///
  /// A screen that embeds the sheet instead of popping it reads the draft from
  /// this callback.
  final ValueChanged<PlannerQuickAddDraft>? onSubmit;

  /// The strings the sheet draws.
  final PlannerLabels labels;

  @override
  State<PlannerQuickAddSheet> createState() => _PlannerQuickAddSheetState();
}

class _PlannerQuickAddSheetState extends State<PlannerQuickAddSheet> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  late PlannerQuickAddKind _kind;
  DateTime? _date;
  PlannerQuickAddOption? _group;
  PlannerQuickAddOption? _place;
  PlannerQuickAddOption? _person;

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

  PlannerQuickAddDraft get _draft => PlannerQuickAddDraft(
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
    required List<PlannerQuickAddOption> options,
    required ValueChanged<PlannerQuickAddOption?> onPicked,
  }) async {
    if (options.isEmpty) return;
    final chosen = await showDialog<PlannerQuickAddOption>(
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
    final colors = plannerColorsOf(context);

    return Padding(
      padding: EdgeInsets.only(
        left: plannerSpaceL,
        right: plannerSpaceL,
        bottom: MediaQuery.viewInsetsOf(context).bottom + plannerSpaceL,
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
          const SizedBox(height: plannerSpaceM),
          SegmentedButton<PlannerQuickAddKind>(
            segments: [
              ButtonSegment(
                value: PlannerQuickAddKind.task,
                label: Text(widget.labels.task),
                icon: Icon(Icons.check_box_outlined),
              ),
              ButtonSegment(
                value: PlannerQuickAddKind.event,
                label: Text(widget.labels.event),
                icon: Icon(Icons.event_outlined),
              ),
              ButtonSegment(
                value: PlannerQuickAddKind.note,
                label: Text(widget.labels.note),
                icon: Icon(Icons.sticky_note_2_outlined),
              ),
            ],
            selected: <PlannerQuickAddKind>{_kind},
            onSelectionChanged: (selection) =>
                setState(() => _kind = selection.first),
          ),
          const SizedBox(height: plannerSpaceM),
          Wrap(
            spacing: plannerSpaceS,
            runSpacing: plannerSpaceS,
            children: [
              PlannerPropertyPill(
                label: _date == null
                    ? widget.labels.date
                    : MaterialLocalizations.of(context).formatShortDate(_date!),
                icon: Icons.calendar_today_outlined,
                color: colors.peach,
                selected: _date != null,
                onTap: _pickDate,
              ),
              if (widget.groups.isNotEmpty)
                PlannerPropertyPill(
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
                PlannerPropertyPill(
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
                PlannerPropertyPill(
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
          const SizedBox(height: plannerSpaceM),
          TextField(
            controller: _notesController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: widget.labels.notes,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: plannerSpaceL),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(widget.labels.cancel),
                ),
              ),
              const SizedBox(width: plannerSpaceS),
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
