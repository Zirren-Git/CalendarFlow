import 'package:flow/ui/brite/quick_add/brite_quick_add.dart';
import 'package:flow/ui/brite/theme/brite_theme.dart';
import 'package:flow/ui/brite/widgets/brite_property_pill.dart';
import '../theme/brite_labels.dart';
import 'package:flutter/material.dart';

/// Width at which the inspector becomes a slide-over rather than a sheet.
const double briteInspectorBreakpoint = 720;

/// Where an item's content comes from, when it is not the user's own calendar.
///
/// The CalDAV details an item carries are the name of the source, its address
/// and when it was last synchronized. An item with no source is one the user
/// wrote themselves, so it has nothing to show and no section is drawn.
class BriteInspectorSource {
  const BriteInspectorSource({required this.name, this.url, this.lastSync});

  /// The name the user gave the source, or the address when they gave none.
  final String name;

  /// The address the source syncs from.
  final String? url;

  /// When the source was last synchronized, already formatted for reading.
  final String? lastSync;
}

/// One item's deep metadata.
///
/// A main screen shows only the summary of an item, so everything else lives
/// here: the notes, the subtasks, the CalDAV details, the linked Places and
/// People, and the recurrence. The inspector takes the item and keeps nothing.
class BriteInspectorItem {
  const BriteInspectorItem({
    required this.title,
    this.subtitle,
    this.kind = BriteQuickAddKind.task,
    this.notes,
    this.subtasks = const <BriteInspectorSubtask>[],
    this.source,
    this.places = const <String>[],
    this.people = const <String>[],
    this.recurrence,
    this.accent,
  });

  /// The item's name.
  final String title;

  /// A line under the name, such as a time.
  final String? subtitle;

  /// What kind of item this is, which decides the section headings.
  final BriteQuickAddKind kind;

  /// The item's own note.
  final String? notes;

  /// The items under this one, in the order they were made.
  final List<BriteInspectorSubtask> subtasks;

  /// The source an event or a note syncs from, or null for the user's own.
  final BriteInspectorSource? source;

  /// The Places linked to this item.
  final List<String> places;

  /// The People linked to this item.
  final List<String> people;

  /// The rule the item repeats on, already formatted for reading.
  ///
  /// Null for an item that does not repeat, so no section is drawn.
  final String? recurrence;

  /// The pastel the item is drawn in.
  final Color? accent;
}

/// One line under an item.
class BriteInspectorSubtask {
  const BriteInspectorSubtask({required this.title, this.done = false});

  final String title;
  final bool done;
}

/// Opens the item's metadata in the shape the screen size allows.
///
/// A wide screen gets a slide-over that keeps the main screen beside it, and a
/// narrow screen gets a rounded bottom sheet. The decision is taken here so a
/// caller never branches on the width itself.
Future<void> showBriteInspector(
  BuildContext context, {
  required BriteInspectorItem item,
  String closeLabel = 'Close',
  BriteLabels labels = const BriteLabels(),
}) {
  final isWide = MediaQuery.sizeOf(context).width >= briteInspectorBreakpoint;
  if (isWide) {
    return _showSlideOver(context, item: item, closeLabel: closeLabel, labels: labels);
  }
  return _showBottomSheet(context, item: item, closeLabel: closeLabel, labels: labels);
}

/// The slide-over on a desktop or a tablet.
///
/// The panel slides in from the right and covers only itself, so the screen
/// that opened it stays visible and the user sees what they are inspecting.
Future<void> _showSlideOver(
  BuildContext context, {
  required BriteInspectorItem item,
  required String closeLabel,
  required BriteLabels labels,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: item.title,
  transitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (context, animation, secondaryAnimation) => Align(
    alignment: Alignment.centerRight,
    child: Padding(
      padding: const EdgeInsets.all(briteSpaceL),
      child: Material(
        color: briteColorsOf(context).card,
        borderRadius: BorderRadius.circular(briteCardRadius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: briteInspectorWidth),
          child: BriteInspectorPanel(
            item: item,
            closeLabel: closeLabel,
            onClose: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    ),
  ),
);

/// The rounded bottom sheet on a phone.
Future<void> _showBottomSheet(
  BuildContext context, {
  required BriteInspectorItem item,
  required String closeLabel,
  required BriteLabels labels,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => BriteInspectorPanel(
    item: item,
    closeLabel: closeLabel,
    onClose: () => Navigator.of(context).pop(),
    labels: labels,
  ),
);

/// The panel that holds one item's metadata.
///
/// The panel is used by both the slide-over and the bottom sheet, so the two
/// shapes cannot drift apart. Every section is drawn whether or not the item
/// has something in it, and an empty section says so rather than disappearing,
/// so the user learns the difference between "no notes" and "not shown".
class BriteInspectorPanel extends StatelessWidget {
  const BriteInspectorPanel({
    super.key,
    required this.item,
    required this.onClose,
    this.closeLabel = 'Close',
    this.labels = const BriteLabels(),
  });

  final BriteInspectorItem item;
  final VoidCallback onClose;
  final String closeLabel;

  /// The strings the panel draws.
  final BriteLabels labels;

  @override
  Widget build(BuildContext context) {
    final colors = briteColorsOf(context);
    final accent = item.accent ?? colors.accent;
    final notes = item.notes?.trim() ?? '';
    final doneCount = item.subtasks.where((task) => task.done).length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(briteSpaceL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: briteWash(accent, alpha: 0.22),
                    borderRadius: BorderRadius.circular(briteChipRadius),
                  ),
                  child: Icon(
                    _iconFor(item.kind),
                    size: 16,
                    color: colors.text,
                  ),
                ),
                const SizedBox(width: briteSpaceM),
                Expanded(
                  child: Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: closeLabel,
                ),
              ],
            ),
            if (item.subtitle != null) ...[
              const SizedBox(height: briteSpaceXs),
              Text(
                item.subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ],
            const SizedBox(height: briteSpaceM),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Section(
                      title: labels.sectionNotes,
                      accent: briteSand,
                      child: Text(
                        notes.isEmpty ? labels.noNotes : notes,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: notes.isEmpty ? colors.textMuted : colors.text,
                        ),
                      ),
                    ),
                    _Section(
                      title: labels.sectionSubtasks,
                      accent: briteMint,
                      trailing: Text(
                        '$doneCount of ${item.subtasks.length}',
                      ),
                      child: item.subtasks.isEmpty
                          ? Text(
                              labels.noSubtasks,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: colors.textMuted),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final subtask in item.subtasks)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: briteSpaceXs,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          subtask.done
                                              ? Icons.check_circle
                                              : Icons.circle_outlined,
                                          size: 14,
                                          color: subtask.done
                                              ? briteMint
                                              : colors.textMuted,
                                        ),
                                        const SizedBox(width: briteSpaceS),
                                        Expanded(
                                          child: Text(
                                            subtask.title,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: colors.text,
                                                  decoration: subtask.done
                                                      ? TextDecoration
                                                            .lineThrough
                                                      : TextDecoration.none,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    _Section(
                      title: labels.sectionRecurrence,
                      accent: britePeach,
                      child: Text(
                        item.recurrence ?? labels.noRecurrence,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: item.recurrence == null
                              ? colors.textMuted
                              : colors.text,
                        ),
                      ),
                    ),
                    _Section(
                      title: labels.sectionSource,
                      accent: briteSky,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.source?.name ?? labels.noSource,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: item.source == null
                                      ? colors.textMuted
                                      : colors.text,
                                ),
                          ),
                          if (item.source?.url != null) ...[
                            const SizedBox(height: briteSpaceXs),
                            BritePropertyPill(
                              label: item.source!.url!,
                              icon: Icons.link,
                              color: briteSky,
                            ),
                          ],
                          if (item.source?.lastSync != null) ...[
                            const SizedBox(height: briteSpaceXs),
                            BritePropertyPill(
                              label: '${labels.synced} ${item.source!.lastSync}',
                              icon: Icons.sync,
                            ),
                          ],
                        ],
                      ),
                    ),
                    _Section(
                      title: labels.sectionPeople,
                      accent: briteLavender,
                      child: _PillGroup(
                        values: item.people,
                        emptyLabel: labels.noPeople,
                        icon: Icons.person_outline,
                        color: briteLavender,
                      ),
                    ),
                    _Section(
                      title: labels.sectionPlaces,
                      accent: briteMint,
                      child: _PillGroup(
                        values: item.places,
                        emptyLabel: labels.noPlaces,
                        icon: Icons.place_outlined,
                        color: briteMint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(BriteQuickAddKind kind) => switch (kind) {
    BriteQuickAddKind.task => Icons.check_box_outlined,
    BriteQuickAddKind.event => Icons.event_outlined,
    BriteQuickAddKind.note => Icons.sticky_note_2_outlined,
  };
}

/// One section of the inspector.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.accent,
    required this.child,
    this.trailing,
  });

  final String title;
  final Color accent;
  final Widget child;

  /// Extra content the section shows beside its title.
  final Widget? trailing;

  @override

  Widget build(BuildContext context) {
    final colors = briteColorsOf(context);

    return Container(
      margin: const EdgeInsets.only(bottom: briteSpaceS),
      padding: const EdgeInsets.all(briteSpaceM),
      decoration: BoxDecoration(
        color: briteWash(accent, alpha: 0.08),
        borderRadius: BorderRadius.circular(briteChipRadius),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.textMuted,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: briteSpaceS),
          child,
        ],
      ),
    );
  }
}

/// A run of pills, or a line saying there are none.
class _PillGroup extends StatelessWidget {
  const _PillGroup({
    required this.values,
    required this.emptyLabel,
    required this.icon,
    required this.color,
  });

  final List<String> values;
  final String emptyLabel;
  final IconData icon;
  final Color color;


  @override
  Widget build(BuildContext context) {
    final colors = briteColorsOf(context);

    if (values.isEmpty) {
      return Text(
        emptyLabel,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: colors.textMuted,
        ),
      );
    }

    return Wrap(
      spacing: briteSpaceS,
      runSpacing: briteSpaceS,
      children: [
        for (final value in values)
          BritePropertyPill(label: value, icon: icon, color: color),
      ],
    );
  }
}
