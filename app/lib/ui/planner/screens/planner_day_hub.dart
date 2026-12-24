import 'package:flow/ui/planner/shell/planner_hub_module.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_checkbox.dart';
import 'package:flow/ui/planner/widgets/planner_module_card.dart';
import 'package:flow/ui/planner/widgets/planner_progress_ring.dart';
import 'package:flow/ui/planner/widgets/planner_property_pill.dart';
import 'package:flutter/material.dart';
import '../theme/planner_labels.dart';

/// Width at which the bento grid becomes two columns.
const double _plannerHubBentoBreakpoint = 840;

/// One task the hub draws.
class PlannerHubTask {
  const PlannerHubTask({
    required this.id,
    required this.title,
    this.done = false,
    this.overdue = false,
    this.dueLabel,
    this.groupLabel,
    this.color,
  });

  /// The identifier the caller writes back, so the hub never invents an id.
  final String id;

  final String title;

  final bool done;

  /// Whether the task was already due before today.
  final bool overdue;

  /// A short line such as "today" or "Friday".
  final String? dueLabel;

  /// The group the task belongs to.
  final String? groupLabel;

  /// The pastel the checkbox is drawn in.
  final Color? color;
}

/// One row of the day timeline.
///
/// The hour and the entry are separate, so a caller that has an event with no
/// start still has a row to put it on.
class PlannerTimelineEntry {
  const PlannerTimelineEntry({
    required this.hour,
    required this.title,
    this.subtitle,
    this.start,
    this.color,
    this.isTask = false,
    this.done = false,
  });

  /// The hour the row shows, 0 to 23.
  final int hour;

  final String title;
  final String? subtitle;

  /// The moment the entry starts, or null for an entry with no time of its own.
  final DateTime? start;

  /// The pastel the block is drawn in.
  final Color? color;

  /// Whether this row is a task the user time-blocked rather than an event.
  final bool isTask;

  /// Whether a time-blocked task is done.
  final bool done;
}

/// One item the connections module highlights.
class PlannerUpcomingEntry {
  const PlannerUpcomingEntry({required this.title, required this.when, this.color});

  final String title;

  /// A line the user reads, such as "Thursday" or "in 3 days".
  final String when;

  final Color? color;
}

/// A Person or a Place an item is linked to.
class PlannerConnection {
  const PlannerConnection({required this.name, this.detail, this.color});

  final String name;
  final String? detail;
  final Color? color;
}

/// One bar of the progress module: a weekday and how much of it is done.
class PlannerBarEntry {
  const PlannerBarEntry({
    required this.label,
    required this.ratio,
    required this.done,
    required this.total,
  });

  final String label;
  final double ratio;
  final int done;
  final int total;
}

/// One square of the heatmap: a day and the share of its tasks that is done.
///
/// A null ratio means the day holds no tasks at all, which the grid draws as
/// an empty square rather than a zero-filled one.
class PlannerHeatDay {
  const PlannerHeatDay({required this.date, this.ratio});

  final DateTime date;
  final double? ratio;
}

/// Everything the day hub draws.///
/// The hub takes its data and keeps none of it, so a test renders the whole hub
/// from a value it builds by hand. The screen reads the cubits and builds this
/// value, which is what keeps the hub testable without a database.
class PlannerDayHubData {
  const PlannerDayHubData({
    this.tasks = const <PlannerHubTask>[],
    this.timeline = const <PlannerTimelineEntry>[],
    this.upcoming = const <PlannerUpcomingEntry>[],
    this.connections = const <PlannerConnection>[],
    this.notes = const <String>[],
    this.weeklyBars = const <PlannerBarEntry>[],
    this.heatDays = const <PlannerHeatDay>[],
  });

  /// The tasks of the selected day, done ones included.
  final List<PlannerHubTask> tasks;

  /// The events and the time-blocked tasks of the day, in time order.
  final List<PlannerTimelineEntry> timeline;

  /// What is coming after today.
  final List<PlannerUpcomingEntry> upcoming;

  /// The People and the Places linked to the day's items.
  final List<PlannerConnection> connections;

  /// The titles of the notes already written, newest first.
  final List<String> notes;

  /// One bar per day of the current week, from the task list.
  final List<PlannerBarEntry> weeklyBars;

  /// One square per day over the last twelve weeks.
  final List<PlannerHeatDay> heatDays;
  /// The tasks that are done, which is the ring's numerator.
  int get doneCount => tasks.where((task) => task.done).length;
}

/// The day hub: a grid of modules that each answer one question.
///
/// The hub is the primary landing experience, so it is one scrollable grid and
/// not a stack of pages. The grid is two columns on a tablet or a desktop and
/// one column on a phone, and the order follows the user's customization.
class PlannerDayHub extends StatelessWidget {
  const PlannerDayHub({
    super.key,
    required this.data,
    this.titles = const <PlannerHubModule, String>{},
    this.customization = const PlannerHubCustomization(),
    this.onToggleTask,
    this.onAddTask,
    this.onAddNote,
    this.onCustomize,
    this.greeting,
    this.dateLabel,
    this.emptyTasksLabel = 'No tasks today',
    this.emptyTimelineLabel = 'Nothing scheduled',
    this.emptyUpcomingLabel = 'Nothing coming up',
    this.notesHint = 'Write a note',
    this.overviewEmptyLabel = 'Nothing scheduled',
    this.overviewDoneLabel = 'Everything is done',
    this.labels = const PlannerLabels(),
    this.onKeepNote,
    this.onReorderModule,
    this.onResizeModule,
  });

  /// Everything the hub draws.
  final PlannerDayHubData data;

  /// The module titles, from the caller's localisation.
  final Map<PlannerHubModule, String> titles;

  /// Which modules are shown, and in what order.
  final PlannerHubCustomization customization;

  /// Reports a task the user checked or unchecked.
  final ValueChanged<PlannerHubTask>? onToggleTask;

  /// Opens the quick-add sheet for a task.
  final VoidCallback? onAddTask;

  /// Opens the quick-add sheet for a note.
  final VoidCallback? onAddNote;

  /// Opens the Customize Hub dialog.
  final VoidCallback? onCustomize;

  /// The greeting the overview shows.
  final String? greeting;

  /// The date the overview shows.
  final String? dateLabel;

  final String emptyTasksLabel;
  final String emptyTimelineLabel;
  final String emptyUpcomingLabel;

  /// The hint the notes field shows when it is empty.
  final String notesHint;

  /// The lines the overview module shows when the day is empty or finished.
  final String overviewEmptyLabel;
  final String overviewDoneLabel;

  /// The strings the hub draws outside the module bodies.
  final PlannerLabels labels;

  /// Receives the note the user typed, so the caller can write it.
  ///
  /// A hub with no note writer still clears the field, because a caller that
  /// only collects notes has nothing to write them to.
  final ValueChanged<String>? onKeepNote;

  /// Moves the module dragged onto the slot at [to] in front of it.
  ///
  /// Null leaves the modules in place and hides the drag, which is what a
  /// read-only hub gets.
  final void Function(PlannerHubModule from, int to)? onReorderModule;

  /// Resizes the module between a column and the whole row.
  final void Function(PlannerHubModule module)? onResizeModule;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= _plannerHubBentoBreakpoint;
        final modules = <Widget>[
          for (final (index, module) in customization.visible.indexed)
            _DragSlot(
              module: module,
              index: index,
              title: titles[module] ?? '',
              resized:
                  customization.sizeOf(module) == PlannerHubModuleSize.wide ||
                  module == PlannerHubModule.overview,
              onReorder: onReorderModule,
              onResize: onResizeModule == null
                  ? null
                  : () => onResizeModule!(module),
              labels: labels,
              child: _moduleFor(module),
            ),
        ];
        return CustomScrollView(
          slivers: [
            if (onCustomize != null)
              SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      right: plannerSpaceL,
                      top: plannerSpaceS,
                    ),
                    child: TextButton.icon(
                      onPressed: onCustomize,
                      icon: const Icon(Icons.tune, size: 16),
                      label: Text(labels.customizeHub),
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.all(plannerSpaceL),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  _layOut(modules, twoColumns),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Puts the modules into the grid.
  ///
  /// A wide module takes the whole row and the normal ones pair up into the
  /// two columns, so the order the user chose stays readable. On a phone
  /// everything is one column in that same order.
  List<Widget> _layOut(List<Widget> modules, bool twoColumns) {
    if (!twoColumns) return modules;

    final rows = <Widget>[];
    final left = <Widget>[];
    final right = <Widget>[];
    void flush() {
      if (left.isEmpty && right.isEmpty) return;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  for (final widget in left)
                    Padding(
                      padding: const EdgeInsets.only(bottom: plannerSpaceM),
                      child: widget,
                    ),
                ],
              ),
            ),
            const SizedBox(width: plannerSpaceM),
            Expanded(
              child: Column(
                children: [
                  for (final widget in right)
                    Padding(
                      padding: const EdgeInsets.only(bottom: plannerSpaceM),
                      child: widget,
                    ),
                ],
              ),
            ),
          ],
        ),
      );
      rows.add(const SizedBox(height: plannerSpaceM));
      left.clear();
      right.clear();
    }

    for (final widget in modules) {
      final wide = widget is _DragSlot && widget.resized;
      if (wide) {
        flush();
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: plannerSpaceM),
            child: widget,
          ),
        );
        continue;
      }
      (left.length <= right.length ? left : right).add(widget);
      if (left.length + right.length == 2) flush();
    }
    flush();
    if (rows.isNotEmpty) rows.removeLast();
    return rows;
  }

  /// The widget one module draws.
  ///
  /// A module that is not recognized falls back to the overview, because a hub
  /// that shows nothing is worse than a hub that shows a duplicate.
  Widget _moduleFor(PlannerHubModule module) {
    final details = plannerHubModuleInfo(titles)[module];
    final title = details?.title ?? '';
    final accent = details?.accent ?? plannerLavender;

    switch (module) {
      case PlannerHubModule.overview:
        return _OverviewModule(
          title: title,
          accent: accent,
          done: data.doneCount,
          total: data.tasks.length,
          greeting: greeting,
          dateLabel: dateLabel,
          emptyLabel: overviewEmptyLabel,
          doneLabel: overviewDoneLabel,
        );
      case PlannerHubModule.tasks:
        return _TasksModule(
          title: title,
          accent: accent,
          tasks: data.tasks,
          onToggleTask: onToggleTask,
          onAdd: onAddTask,
          emptyLabel: emptyTasksLabel,
        );
      case PlannerHubModule.timeline:
        return _TimelineModule(
          title: title,
          accent: accent,
          entries: data.timeline,
          emptyLabel: emptyTimelineLabel,
        );
      case PlannerHubModule.notes:
        return _NotesModule(
          title: title,
          accent: accent,
          hint: notesHint,
          onAdd: onAddNote,
          onKeepNote: onKeepNote,
          labels: labels,
        );
      case PlannerHubModule.progress:
        return _ProgressModule(
          title: title,
          accent: accent,
          bars: data.weeklyBars,
          emptyLabel: labels.emptyTimeline,
        );
      case PlannerHubModule.heatmap:
        return _HeatmapModule(
          title: title,
          accent: accent,
          days: data.heatDays,
        );
      case PlannerHubModule.connections:
        return _ConnectionsModule(
          title: title,
          accent: accent,
          upcoming: data.upcoming,
          connections: data.connections,
          emptyLabel: emptyUpcomingLabel,
        );
    }
  }
}

/// Date, greeting and the ring of done work.
class _OverviewModule extends StatelessWidget {
  const _OverviewModule({
    required this.title,
    required this.accent,
    required this.done,
    required this.total,
    this.emptyLabel = 'Nothing scheduled',
    this.doneLabel = 'Everything is done',
    this.greeting,
    this.dateLabel,
  });

  final String title;
  final Color accent;
  final int done;
  final int total;

  /// The line the overview shows when the day has nothing in it.
  final String emptyLabel;

  /// The line the overview shows when everything is done.
  final String doneLabel;

  final String? greeting;
  final String? dateLabel;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return PlannerModuleCard(
      title: title,
      icon: Icons.today_outlined,
      accent: accent,
      collapsible: false,
      child: Row(
        children: [
          PlannerProgressRing(
            progress: total == 0 ? 0 : done / total,
            accent: accent,
            label: '$done',
            sublabel: 'of $total',
          ),
          const SizedBox(width: plannerSpaceL),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (greeting != null)
                  Text(
                    greeting!,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: colors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (dateLabel != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    dateLabel!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: plannerSpaceS),
                Text(
                  total == 0
                      ? emptyLabel
                      : done == total
                          ? doneLabel
                          : '$done of $total done',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The tasks of the day, with an overdue mark and a group pill.
class _TasksModule extends StatelessWidget {
  const _TasksModule({
    required this.title,
    required this.accent,
    required this.tasks,
    required this.emptyLabel,
    this.onToggleTask,
    this.onAdd,
  });

  final String title;
  final Color accent;
  final List<PlannerHubTask> tasks;
  final String emptyLabel;
  final ValueChanged<PlannerHubTask>? onToggleTask;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return PlannerModuleCard(
      title: title,
      icon: Icons.check_box_outlined,
      accent: accent,
      onAdd: onAdd,
      child: tasks.isEmpty
          ? Text(
              emptyLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
            )
          : Column(
              children: [
                for (final task in tasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: plannerSpaceS),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PlannerCheckbox(
                          value: task.done,
                          color: task.color ?? accent,
                          onChanged: onToggleTask == null
                              ? null
                              : (_) => onToggleTask!(task),
                          semanticLabel: task.title,
                        ),
                        const SizedBox(width: plannerSpaceM),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.title,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: colors.text,
                                      decoration: task.done
                                          ? TextDecoration.lineThrough
                                          : TextDecoration.none,
                                    ),
                              ),
                              if (task.dueLabel != null ||
                                  task.groupLabel != null) ...[
                                const SizedBox(height: plannerSpaceXs),
                                Wrap(
                                  spacing: plannerSpaceS,
                                  runSpacing: plannerSpaceXs,
                                  children: [
                                    if (task.dueLabel != null)
                                      PlannerPropertyPill(
                                        label: task.dueLabel!,
                                        icon: Icons.schedule_outlined,
                                        color: task.overdue
                                            ? plannerRose
                                            : plannerPeach,
                                      ),
                                    if (task.groupLabel != null)
                                      PlannerPropertyPill(
                                        label: task.groupLabel!,
                                        icon: Icons.folder_outlined,
                                        color: plannerLavender,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// The day's events and time-blocked tasks as one hourly schedule.
class _TimelineModule extends StatelessWidget {
  const _TimelineModule({
    required this.title,
    required this.accent,
    required this.entries,
    required this.emptyLabel,
  });

  final String title;
  final Color accent;
  final List<PlannerTimelineEntry> entries;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    return PlannerModuleCard(
      title: title,
      icon: Icons.schedule_outlined,
      accent: accent,
      child: entries.isEmpty
          ? Text(
              emptyLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
            )
          // One timeline shared by events and by time-blocked tasks, so a task
          // the user blocked beside an event of the same hour reads as one
          // schedule.
          : Column(
              children: [
                for (final entry in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: plannerSpaceS),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text(
                            entry.start == null ? '' : _hourLabel(entry.hour),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: colors.textMuted),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: plannerSpaceM,
                              vertical: plannerSpaceS,
                            ),
                            decoration: BoxDecoration(
                              color: plannerWash(entry.color ?? accent, alpha: 0.20),
                              borderRadius: BorderRadius.circular(plannerChipRadius),
                              border: Border.all(color: colors.hairline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: colors.text,
                                        decoration: entry.done
                                            ? TextDecoration.lineThrough
                                            : TextDecoration.none,
                                      ),
                                ),
                                if (entry.subtitle != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    entry.subtitle!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: colors.textMuted),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  static String _hourLabel(int hour) =>
      '${hour.toString().padLeft(2, '0')}:00';
}

/// A place to type a note without leaving the hub.
class _NotesModule extends StatefulWidget {
  const _NotesModule({
    required this.title,
    required this.accent,
    required this.hint,
    this.onAdd,
    this.onKeepNote,
    this.labels = const PlannerLabels(),
  });

  final String title;
  final Color accent;
  final String hint;
  final VoidCallback? onAdd;

  /// Receives the text the user typed.
  final ValueChanged<String>? onKeepNote;

  /// The strings the module draws outside its body.
  final PlannerLabels labels;

  @override
  State<_NotesModule> createState() => _NotesModuleState();
}

class _NotesModuleState extends State<_NotesModule> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Hands the typed text to the caller, and clears the field on success.
  ///
  /// The module holds no note of its own, so a rebuild cannot lose one: the
  /// field is emptied only after the text has been handed over. A hub with no
  /// note writer still clears the field, because it has nowhere to put one.
  void _keep() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onKeepNote?.call(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return PlannerModuleCard(
      title: widget.title,
      icon: Icons.sticky_note_2_outlined,
      accent: widget.accent,
      onAdd: widget.onAdd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            maxLines: 3,
            minLines: 2,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: widget.hint,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: plannerSpaceS),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _keep,
              icon: const Icon(Icons.check, size: 16),
              label: Text(widget.labels.keep),
            ),
          ),
        ],
      ),
    );
  }
}

/// What is coming, and who and where it is with.
class _ConnectionsModule extends StatelessWidget {
  const _ConnectionsModule({
    required this.title,
    required this.accent,
    required this.upcoming,
    required this.connections,
    required this.emptyLabel,
  });

  final String title;
  final Color accent;
  final List<PlannerUpcomingEntry> upcoming;
  final List<PlannerConnection> connections;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    return PlannerModuleCard(
      title: title,
      icon: Icons.people_outline,
      accent: accent,
      child: upcoming.isEmpty && connections.isEmpty
          ? Text(
              emptyLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: plannerColorsOf(context).textMuted,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in upcoming)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      Icons.event_outlined,
                      size: 18,
                      color: entry.color ?? accent,
                    ),
                    title: Text(entry.title),
                    trailing: PlannerPropertyPill(label: entry.when),
                  ),
                if (connections.isNotEmpty) ...[
                  const Divider(height: plannerSpaceL),
                  Wrap(
                    spacing: plannerSpaceS,
                    runSpacing: plannerSpaceS,
                    children: [
                      for (final connection in connections)
                        PlannerPropertyPill(
                          label: connection.detail == null
                              ? connection.name
                              : '${connection.name} ${connection.detail}',
                          icon: Icons.person_outline,
                          color: connection.color ?? plannerMint,
                        ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}


/// A hub slot: a module card that can be dragged to a new place and resized.
///
/// The drag waits for a long press, so a vertical swipe still scrolls the hub
/// instead of lifting a card the user meant to scroll past. The resize grip
/// floats over the card corner, which keeps the card header free for its own
/// actions.
class _DragSlot extends StatelessWidget {
  const _DragSlot({
    required this.module,
    required this.index,
    required this.title,
    required this.resized,
    required this.onReorder,
    required this.onResize,
    required this.labels,
    required this.child,
  });

  final PlannerHubModule module;
  final int index;
  final String title;
  final bool resized;
  final void Function(PlannerHubModule from, int to)? onReorder;
  final VoidCallback? onResize;
  final PlannerLabels labels;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final theme = Theme.of(context);
    if (onReorder == null) {
      return _stack(context, child);
    }
    return Draggable<PlannerHubModule>(
      data: module,
      feedback: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(plannerCardRadius),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(plannerCardRadius),
            boxShadow: plannerShadows(colors.shadow, lifted: true),
          ),
          padding: const EdgeInsets.all(plannerSpaceM),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: colors.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: _stack(context, child),
      ),
      child: DragTarget<PlannerHubModule>(
        onWillAcceptWithDetails: (details) => details.data != module,
        onAcceptWithDetails: (details) => onReorder!(details.data, index),
        builder: (context, candidate, rejected) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(plannerCardRadius + 4),
            border: Border.all(
              color: candidate.isNotEmpty
                  ? colors.accent
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: _stack(context, child),
        ),
      ),
    );
  }

  Widget _stack(BuildContext context, Widget card) {
    final colors = plannerColorsOf(context);
    return Stack(
      children: [
        card,
        if (onResize != null)
          Positioned(
            right: plannerSpaceS,
            bottom: plannerSpaceS,
            child: Tooltip(
              message: resized
                  ? labels.resize
                  : labels.resizeWide,
              child: Material(
                color: colors.card.withValues(alpha: 0.85),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onResize,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      resized
                          ? Icons.close_fullscreen
                          : Icons.open_in_full,
                      size: 14,
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Bars of how much work each day of the week holds.
class _ProgressModule extends StatelessWidget {
  const _ProgressModule({
    required this.title,
    required this.accent,
    required this.bars,
    required this.emptyLabel,
  });

  final String title;
  final Color accent;
  final List<PlannerBarEntry> bars;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final theme = Theme.of(context);
    return PlannerModuleCard(
      title: title,
      icon: Icons.bar_chart,
      accent: accent,
      collapsible: false,
      child: bars.isEmpty
          ? Text(
              emptyLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
            )
          : Column(
              children: [
                for (final bar in bars)
                  Padding(
                    padding: const EdgeInsets.only(bottom: plannerSpaceS),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 36,
                          child: Text(
                            bar.label,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) =>
                                AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut,
                              height: 8,
                              decoration: BoxDecoration(
                                color: plannerWash(accent, alpha: 0.18),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: bar.ratio.clamp(0.0, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: plannerSpaceS),
                        SizedBox(
                          width: 40,
                          child: Text(
                            '${bar.done}/${bar.total}',
                            textAlign: TextAlign.right,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// A grid of squares, one per day, filled by how much of the day was done.
class _HeatmapModule extends StatelessWidget {
  const _HeatmapModule({
    required this.title,
    required this.accent,
    required this.days,
  });

  final String title;
  final Color accent;
  final List<PlannerHeatDay> days;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    return PlannerModuleCard(
      title: title,
      icon: Icons.grid_view,
      accent: accent,
      collapsible: false,
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final day in days)
            Tooltip(
              message:
                  '${day.date.toIso8601String().substring(0, 10)}  '
                  '${day.ratio == null ? '' : '${(day.ratio! * 100).round()}%'}',
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: day.ratio == null
                      ? colors.hairline
                      : plannerWash(accent, alpha: 0.25 + day.ratio! * 0.75),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
