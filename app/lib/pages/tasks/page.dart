import 'package:flow/helpers/date.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/widgets/confirm_delete.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Preparation tasks for lessons and tests, plus manual tasks.
///
/// The page is deliberately simple: a task is a title, optional notes and an
/// optional due moment. A task can be attached to a lesson or a test, but the
/// schedule is not required to use the page.
class TasksPage extends StatelessWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return FlowNavigation(
      title: localizations.tasks,
      actions: [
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
          return ListView.builder(
            itemCount: tasks.length,
            itemBuilder: (context, index) {
              final task = tasks[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: ListTile(
                  leading: Checkbox(
                    value: task.done,
                    onChanged: (_) =>
                        context.read<TaskCubit>().toggleTask(task.id),
                  ),
                  title: Text(
                    task.title,
                    style: TextStyle(
                      decoration: task.done
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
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
                            message: localizations.deleteTaskDescription(
                              task.title,
                            ),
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
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTaskEditor(context),
        icon: const PhosphorIcon(PhosphorIconsLight.plus),
        label: Text(localizations.addTask),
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
