/// Writes what the quick-add sheet collected.
///
/// Every write goes through a path the app already has, so nothing new is
/// stored and nothing about the storage rules changes:
///
/// * a task goes to `TaskCubit.addTask`,
/// * an event goes to `CalendarItemService.createCalendarItem`,
/// * a note goes to `NoteService.createNote`.
///
/// A write that cannot be done is reported rather than thrown, because a sheet
/// the user already filled in must not take the screen down.
library;

import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/item/service.dart';
import 'package:flow_api/models/note/model.dart';

import '../../../cubits/flow.dart';
import '../../../cubits/task.dart';
import '../../../models/school_task.dart';
import 'planner_quick_add.dart';

/// What a quick-add write produced, for the caller to report.
sealed class PlannerWriteResult {
  const PlannerWriteResult();
}

/// The write took.
class PlannerWriteDone extends PlannerWriteResult {
  const PlannerWriteDone();
}

/// The write was refused, and the reason the user reads.
class PlannerWriteFailed extends PlannerWriteResult {
  const PlannerWriteFailed(this.reason);

  final String reason;
}

/// Writes a draft the quick-add sheet filled.
class PlannerQuickAddWriter {
  const PlannerQuickAddWriter({
    required this.flow,
    required this.tasks,
  });

  /// The cubit that knows the sources a write can land on.
  final FlowCubit flow;

  /// The cubit that holds the preparation tasks.
  final TaskCubit tasks;

  /// Writes [draft], and reports what happened.
  Future<PlannerWriteResult> write(PlannerQuickAddDraft draft) async {
    if (!draft.isValid) return const PlannerWriteFailed('Add a title first.');
    switch (draft.kind) {
      case PlannerQuickAddKind.task:
        return _writeTask(draft);
      case PlannerQuickAddKind.event:
        return _writeEvent(draft);
      case PlannerQuickAddKind.note:
        return _writeNote(draft);
    }
  }

  Future<PlannerWriteResult> _writeTask(PlannerQuickAddDraft draft) async {
    await tasks.addTask(
      SchoolTask(
        id: '',
        title: draft.title,
        notes: draft.notes,
        dueAt: draft.date,
      ),
    );
    return const PlannerWriteDone();
  }

  Future<PlannerWriteResult> _writeEvent(PlannerQuickAddDraft draft) async {
    final service = _writableCalendar();
    if (service == null) {
      return const PlannerWriteFailed('No calendar can be written to.');
    }
    final start = draft.date ?? DateTime.now();
    final item = FixedCalendarItem(
      name: draft.title,
      description: draft.notes,
      start: start,
      end: start.add(const Duration(hours: 1)),
    );
    await service.createCalendarItem(item);
    return const PlannerWriteDone();
  }

  Future<PlannerWriteResult> _writeNote(PlannerQuickAddDraft draft) async {
    for (final source in flow.getCurrentServices()) {
      final note = source.note;
      if (note == null || !note.isEditable) continue;
      await note.createNote(
        Note(name: draft.title, description: draft.notes),
      );
      return const PlannerWriteDone();
    }
    return const PlannerWriteFailed('No notebook can be written to.');
  }

  /// The first current source whose calendar can be written.
  ///
  /// A read-only source, such as an imported iCal feed, is skipped, so a write
  /// never lands somewhere it would be lost on the next synchronization.
  CalendarItemService? _writableCalendar() {
    for (final source in flow.getCurrentServices()) {
      final calendar = source.calendarItem;
      if (calendar == null || !calendar.isEditable) continue;
      return calendar;
    }
    return null;
}
}
