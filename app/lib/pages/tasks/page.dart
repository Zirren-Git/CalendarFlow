import 'package:flow/helpers/date.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/widgets/confirm_delete.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/widgets/planner_press.dart';
import 'package:flow/ui/planner/widgets/planner_view_segment.dart';
import 'package:intl/intl.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Preparation tasks for lessons and tests, plus manual tasks.
///
/// The page is deliberately simple: a task is a title, optional notes and an
/// optional due moment. A task can be attached to a lesson or a test, but the
/// schedule is not required to use the page.
/// Preparation tasks for lessons and tests, plus manual tasks.
///
/// The page draws the tasks as a list with priority markers and indented
/// sub-levels under the lesson or test they belong to, or as a board with one
/// column per state, where dragging a card between columns changes its state.
class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

/// The two ways the tasks can be drawn.
enum _TasksView { list, board }

class _TasksPageState extends State<TasksPage> {
  _TasksView _view = _TasksView.list;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return FlowNavigation(
      title: localizations.tasks,
      actions: [
        Tooltip(
          message: localizations.tasks,
          child: PlannerViewSegment<_TasksView>(
            options: const [
              PlannerViewSegmentOption<_TasksView>(
                value: _TasksView.list,
                icon: Icons.view_list_outlined,
              ),
              PlannerViewSegmentOption<_TasksView>(
                value: _TasksView.board,
                icon: Icons.view_column_outlined,
              ),
            ],
            selected: _view,
            onChanged: (view) => setState(() => _view = view),
            semanticsLabel: localizations.tasks,
          ),
        ),
        IconButton(
          tooltip: localizations.clearCompleted,
          icon: const PhosphorIcon(PhosphorIconsLight.broom),
          onPressed: () => context.read<TaskCubit>().clearCompleted(),
        ),
      ],
      body: BlocBuilder<TaskCubit, List<SchoolTask>>(
        builder: (context, tasks) {
          if (tasks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PhosphorIcon(
                      PhosphorIconsLight.checkSquare,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      localizations.noTasks,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      localizations.noTasksDescription,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }
          return _view == _TasksView.list
              ? _TaskList(tasks: tasks)
              : _TaskBoard(tasks: tasks);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTaskEditor(context),
        icon: const PhosphorIcon(PhosphorIconsLight.plus),
        label: Text(localizations.addTask),
      ),
    );
  }
}

/// The colour a task's due moment marks: red once it is late, amber within a
/// day, and calm otherwise.
Color taskPriorityColor(BuildContext context, SchoolTask task) {
  final theme = _PriorityTheme.of(context);
  final due = task.dueAt;
  if (due == null) return theme.calm;
  if (task.done) return theme.calm;
  final now = DateTime.now();
  if (due.isBefore(now)) return theme.late;
  if (due.difference(now).inHours <= 24) return theme.soon;
  return theme.calm;
}

/// The three marks a priority dot can take, read from the theme so the dots
/// follow the design the user picked.
class _PriorityTheme {
  const _PriorityTheme({
    required this.late,
    required this.soon,
    required this.calm,
  });

  final Color late;
  final Color soon;
  final Color calm;

  factory _PriorityTheme.of(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _PriorityTheme(
      late: scheme.error,
      soon: scheme.tertiary,
      calm: scheme.outlineVariant,
    );
  }
}

/// The list of tasks: groups under their lesson or test, indented under it.
class _TaskList extends StatelessWidget {
  const _TaskList({required this.tasks});

  final List<SchoolTask> tasks;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    final seen = <String>{};
    var inGroup = false;
    for (final task in tasks) {
      final group = task.isLinked ? task.linkTitle : '';
      if (group.isNotEmpty && group != _lastGroup(seen)) {
        if (seen.add(group)) {
          rows.add(_TaskGroupHeader(title: group));
          inGroup = true;
        }
      }
      if (group.isEmpty) inGroup = false;
      rows.add(
        Padding(
          padding: EdgeInsets.only(left: inGroup ? 24 : 0),
          // The press wrapper scales the row while a finger holds it. The
          // row keeps its own ListTile gestures, because PlannerPress
          // listens to raw pointers and never enters the gesture arena.
          child: PlannerPress(
            child: _TaskCard(
              task: task,
              priority: taskPriorityColor(context, task),
            ),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: rows,
    );
  }

  String _lastGroup(Set<String> seen) => seen.isEmpty ? '' : seen.last;
}

/// The heading a group of linked tasks sits under.
class _TaskGroupHeader extends StatelessWidget {
  const _TaskGroupHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// One task card, with its checkbox, priority dot and actions.
class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.priority});

  final SchoolTask task;
  final Color priority;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: task.done
            ? theme.colorScheme.surfaceContainerLow
            : theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Checkbox(
          value: task.done,
          onChanged: (_) => context.read<TaskCubit>().toggleTask(task.id),
        ),
        title: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: priority,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: Text(
                task.title,
                style: TextStyle(
                  decoration: task.done
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text(_subtitle(context, task)),
        isThreeLine: _subtitle(context, task).contains('\n'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: localizations.editTask,
              icon: const PhosphorIcon(PhosphorIconsLight.pencil),
              onPressed: () => showTaskEditor(context, task: task),
            ),
            IconButton(
              tooltip: localizations.delete,
              icon: const PhosphorIcon(PhosphorIconsLight.trash),
              onPressed: () async {
                final confirmed = await confirmDelete(
                  context,
                  title: localizations.deleteTask(task.title),
                  message: localizations.deleteTaskDescription(task.title),
                );
                if (confirmed && context.mounted) {
                  await context.read<TaskCubit>().removeTask(task.id);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  String _subtitle(BuildContext context, SchoolTask task) {
    final localizations = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final parts = <String>[];
    if (task.dueAt != null) {
      parts.add(
        DateFormat.yMMMMEEEEd(locale).add_Hm().formatCapitalized(task.dueAt!),
      );
    }
    if (task.isLinked && task.linkTitle.isNotEmpty) {
      parts.add('${localizations.linkedTask}: ${task.linkTitle}');
    }
    if (task.notes.isNotEmpty) parts.add(task.notes);
    return parts.join('\n');
  }
}

/// The board: one column per state, cards dragged between them.
class _TaskBoard extends StatelessWidget {
  const _TaskBoard({required this.tasks});

  final List<SchoolTask> tasks;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BoardColumn(
            title: 'Open',
            tasks: tasks.where((task) => !task.done).toList(),
            done: false,
          ),
          const SizedBox(width: 12),
          _BoardColumn(
            title: 'Done',
            tasks: tasks.where((task) => task.done).toList(),
            done: true,
          ),
        ],
      ),
    );
  }
}

/// One column of the board: a header and the cards whose state it owns.
class _BoardColumn extends StatelessWidget {
  const _BoardColumn({
    required this.title,
    required this.tasks,
    required this.done,
  });

  final String title;
  final List<SchoolTask> tasks;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 320,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 4,
            ),
            child: Text(
              '$title  ${tasks.length}',
              style: theme.textTheme.titleSmall,
            ),
          ),
          Expanded(
            child: DragTarget<SchoolTask>(
              onWillAcceptWithDetails: (details) =>
                  details.data.done != done,
              onAcceptWithDetails: (details) {
                context.read<TaskCubit>().toggleTask(details.data.id);
              },
              builder: (context, candidate, rejected) => AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                decoration: BoxDecoration(
                  color: candidate.isNotEmpty
                      ? theme.colorScheme.surfaceContainerHigh
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: candidate.isNotEmpty
                        ? theme.colorScheme.primary
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: ListView(
                  padding: const EdgeInsets.all(4),
                  children: [
                    for (final task in tasks)
                      Draggable<SchoolTask>(
                        data: task,
                        feedback: Material(
                          color: theme.colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                          elevation: 6,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Text(task.title),
                          ),
                        ),
                        childWhenDragging: Opacity(
                          opacity: 0.35,
                          child: _TaskCard(
                            task: task,
                            priority: taskPriorityColor(context, task),
                          ),
                        ),
                        child: _TaskCard(
                          task: task,
                          priority: taskPriorityColor(context, task),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the task editor. Pass [task] to edit an existing one, or [linkKind],
/// [linkId] and [linkTitle] to attach a new task to the school timetable.
Future<void> showTaskEditor(
  BuildContext context, {
  SchoolTask? task,
  SchoolLinkKind linkKind = SchoolLinkKind.none,
  String linkId = '',
  String linkTitle = '',
}) async {
  await showDialog<void>(
    context: context,
    builder: (context) => TaskDialog(
      task: task,
      linkKind: linkKind,
      linkId: linkId,
      linkTitle: linkTitle,
    ),
  );
}

class TaskDialog extends StatefulWidget {
  const TaskDialog({
    super.key,
    this.task,
    this.linkKind = SchoolLinkKind.none,
    this.linkId = '',
    this.linkTitle = '',
  });

  final SchoolTask? task;
  final SchoolLinkKind linkKind;
  final String linkId;
  final String linkTitle;

  @override
  State<TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<TaskDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late bool _hasDue;
  late DateTime _due;
  late bool _includeTime;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.task;
    final now = DateTime.now();
    _titleController = TextEditingController(text: initial?.title ?? '');
    _notesController = TextEditingController(text: initial?.notes ?? '');
    _hasDue = initial?.dueAt != null;
    _due = initial?.dueAt ?? DateTime(now.year, now.month, now.day + 1, 12);
    _includeTime = initial?.dueAt != null
        ? (initial!.dueAt!.hour != 0 || initial.dueAt!.minute != 0)
        : true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = AppLocalizations.of(context).saveFailed);
      return;
    }
    final cubit = context.read<TaskCubit>();
    final existing = widget.task;
    final linkKind = existing?.linkKind ?? widget.linkKind;
    final linkId = existing?.linkId ?? widget.linkId;
    final linkTitle = existing?.linkTitle ?? widget.linkTitle;
    final due = _hasDue
        ? (_includeTime ? _due : DateTime(_due.year, _due.month, _due.day))
        : null;
    final task =
        existing ??
        SchoolTask(
          id: '',
          title: title,
          linkKind: linkKind,
          linkId: linkId,
          linkTitle: linkTitle,
        );
    final updated = task.copyWith(
      title: title,
      notes: _notesController.text,
      dueAt: due,
      clearDue: !_hasDue,
      done: task.done,
      linkKind: linkKind,
      linkId: linkId,
      linkTitle: linkTitle,
    );
    if (existing == null) {
      await cubit.addTask(updated);
    } else {
      await cubit.updateTask(updated);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ResponsiveAlertDialog(
      title: Text(
        widget.task == null ? localizations.addTask : localizations.editTask,
      ),
      constraints: const BoxConstraints(maxWidth: LeapBreakpoints.compact),
      content: ListView(
        shrinkWrap: true,
        children: [
          if (_error != null) ...[
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _titleController,
            decoration: InputDecoration(
              labelText: localizations.taskTitle,
              filled: true,
            ),
            autofocus: true,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notesController,
            decoration: InputDecoration(
              labelText: localizations.taskNotes,
              border: const OutlineInputBorder(),
            ),
            minLines: 2,
            maxLines: 5,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            title: Text(localizations.dueDate),
            value: _hasDue,
            onChanged: (value) => setState(() => _hasDue = value),
          ),
          if (_hasDue) ...[
            DateTimeField(
              label: localizations.dueDate,
              initialValue: _due,
              onChanged: (value) {
                if (value != null) setState(() => _due = value);
              },
              canBeEmpty: false,
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              title: Text(localizations.dueTime),
              value: _includeTime,
              onChanged: (value) =>
                  setState(() => _includeTime = value ?? false),
            ),
          ],
          if (widget.linkTitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.link),
              title: Text(localizations.linkedTask),
              subtitle: Text(widget.linkTitle),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localizations.cancel),
        ),
        ElevatedButton(onPressed: _save, child: Text(localizations.save)),
      ],
    );
  }
}