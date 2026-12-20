import 'package:flow/ui/planner/quick_add/planner_quick_add.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_property_pill.dart';
import '../theme/planner_labels.dart';
import 'package:flutter/material.dart';

/// Width at which the inspector becomes a slide-over rather than a sheet.
const double plannerInspectorBreakpoint = 720;

/// Where an item's content comes from, when it is not the user's own calendar.
///
/// The CalDAV details an item carries are the name of the source, its address
/// and when it was last synchronized. An item with no source is one the user
/// wrote themselves, so it has nothing to show and no section is drawn.
class PlannerInspectorSource {
  const PlannerInspectorSource({required this.name, this.url, this.lastSync});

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
class PlannerInspectorItem {
  const PlannerInspectorItem({
    required this.title,
    this.subtitle,
    this.kind = PlannerQuickAddKind.task,
    this.notes,
    this.subtasks = const <PlannerInspectorSubtask>[],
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
  final PlannerQuickAddKind kind;

  /// The item's own note.
  final String? notes;

  /// The items under this one, in the order they were made.
  final List<PlannerInspectorSubtask> subtasks;

  /// The source an event or a note syncs from, or null for the user's own.
  final PlannerInspectorSource? source;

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
class PlannerInspectorSubtask {
  const PlannerInspectorSubtask({required this.title, this.done = false});

  final String title;
  final bool done;
}

/// Opens the item's metadata in the shape the screen size allows.
///
/// A wide screen gets a slide-over that keeps the main screen beside it, and a
/// narrow screen gets a rounded bottom sheet. The decision is taken here so a
/// caller never branches on the width itself.
Future<void> showPlannerInspector(
  BuildContext context, {
  required PlannerInspectorItem item,
  String closeLabel = 'Close',
  PlannerLabels labels = const PlannerLabels(),
}) {
  final isWide = MediaQuery.sizeOf(context).width >= plannerInspectorBreakpoint;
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
  required PlannerInspectorItem item,
  required String closeLabel,
  required PlannerLabels labels,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: item.title,
  transitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (context, animation, secondaryAnimation) => Align(
    alignment: Alignment.centerRight,
    child: Padding(
      padding: const EdgeInsets.all(plannerSpaceL),
      child: Material(
        color: plannerColorsOf(context).card,
        borderRadius: BorderRadius.circular(plannerCardRadius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: plannerInspectorWidth),
          child: PlannerInspectorPanel(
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
  required PlannerInspectorItem item,
  required String closeLabel,
  required PlannerLabels labels,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => PlannerInspectorPanel(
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
class PlannerInspectorPanel extends StatelessWidget {
  const PlannerInspectorPanel({
    super.key,
    required this.item,
    required this.onClose,
    this.closeLabel = 'Close',
    this.labels = const PlannerLabels(),
  });

  final PlannerInspectorItem item;
  final VoidCallback onClose;
  final String closeLabel;

  /// The strings the panel draws.
  final PlannerLabels labels;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final accent = item.accent ?? colors.accent;
    final notes = item.notes?.trim() ?? '';
    final doneCount = item.subtasks.where((task) => task.done).length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(plannerSpaceL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: plannerWash(accent, alpha: 0.22),
                    borderRadius: BorderRadius.circular(plannerChipRadius),
                  ),
                  child: Icon(
                    _iconFor(item.kind),
                    size: 16,
                    color: colors.text,
                  ),
                ),
                const SizedBox(width: plannerSpaceM),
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
              const SizedBox(height: plannerSpaceXs),
              Text(
                item.subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ],
            const SizedBox(height: plannerSpaceM),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Section(
                      title: labels.sectionNotes,
                      accent: plannerSand,
                      child: Text(
                        notes.isEmpty ? labels.noNotes : notes,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: notes.isEmpty ? colors.textMuted : colors.text,
                        ),
                      ),
                    ),
                    _Section(
                      title: labels.sectionSubtasks,
                      accent: plannerMint,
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
                                      bottom: plannerSpaceXs,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          subtask.done
                                              ? Icons.check_circle
                                              : Icons.circle_outlined,
                                          size: 14,
                                          color: subtask.done
                                              ? plannerMint
                                              : colors.textMuted,
                                        ),
                                        const SizedBox(width: plannerSpaceS),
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
                      accent: plannerPeach,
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
                      accent: plannerSky,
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
                            const SizedBox(height: plannerSpaceXs),
                            PlannerPropertyPill(
                              label: item.source!.url!,
                              icon: Icons.link,
                              color: plannerSky,
                            ),
                          ],
                          if (item.source?.lastSync != null) ...[
                            const SizedBox(height: plannerSpaceXs),
                            PlannerPropertyPill(
                              label: '${labels.synced} ${item.source!.lastSync}',
                              icon: Icons.sync,
                            ),
                          ],
                        ],
                      ),
                    ),
                    _Section(
                      title: labels.sectionPeople,
                      accent: plannerLavender,
                      child: _PillGroup(
                        values: item.people,
                        emptyLabel: labels.noPeople,
                        icon: Icons.person_outline,
                        color: plannerLavender,
                      ),
                    ),
                    _Section(
                      title: labels.sectionPlaces,
                      accent: plannerMint,
                      child: _PillGroup(
                        values: item.places,
                        emptyLabel: labels.noPlaces,
                        icon: Icons.place_outlined,
                        color: plannerMint,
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

  static IconData _iconFor(PlannerQuickAddKind kind) => switch (kind) {
    PlannerQuickAddKind.task => Icons.check_box_outlined,
    PlannerQuickAddKind.event => Icons.event_outlined,
    PlannerQuickAddKind.note => Icons.sticky_note_2_outlined,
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
    final colors = plannerColorsOf(context);

    return Container(
      margin: const EdgeInsets.only(bottom: plannerSpaceS),
      padding: const EdgeInsets.all(plannerSpaceM),
      decoration: BoxDecoration(
        color: plannerWash(accent, alpha: 0.08),
        borderRadius: BorderRadius.circular(plannerChipRadius),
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
          const SizedBox(height: plannerSpaceS),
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
    final colors = plannerColorsOf(context);

    if (values.isEmpty) {
      return Text(
        emptyLabel,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: colors.textMuted,
        ),
      );
    }

    return Wrap(
      spacing: plannerSpaceS,
      runSpacing: plannerSpaceS,
      children: [
        for (final value in values)
          PlannerPropertyPill(label: value, icon: icon, color: color),
      ],
    );
  }
}
