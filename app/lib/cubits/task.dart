import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/school_task.dart';

/// Stores preparation tasks that belong to lessons and tests.
///
/// The cubit is local on purpose: the upstream school schedules carry no task
/// list, and a preparation task is the student's own plan. It is therefore kept
/// in preferences, not written back into the calendar database.
class TaskCubit extends Cubit<List<SchoolTask>> {
  TaskCubit(this._prefs)
    : super(SchoolTask.decodeList(_prefs.getString(_key))) {
    if (state.isEmpty) return;
    final normalized = _sortTasks(state);
    if (!const ListEquality<SchoolTask>().equals(normalized, state)) {
      emit(normalized);
      unawaited(_prefs.setString(_key, SchoolTask.encodeList(normalized)));
    }
  }

  static const String _key = 'schoolTasks';

  final SharedPreferences _prefs;
  late List<SchoolTask> _normalized;
  int _generatedIds = 0;

  /// Tasks whose work is still open, soonest relevant first.
  List<SchoolTask> get openTasks => state.where((task) => !task.done).toList();

  /// Tasks attached to [linkId] and [kind], in insertion order.
  List<SchoolTask> tasksFor(SchoolLinkKind kind, String linkId) {
    if (linkId.isEmpty) return const [];
    return state
        .where((task) => task.linkKind == kind && task.linkId == linkId)
        .toList(growable: false);
  }

  SchoolTask? task(String id) =>
      state.firstWhereOrNull((task) => task.id == id);

  Future<SchoolTask> addTask(SchoolTask task) async {
    final normalized = task.copyWith(
      title: task.title.trim(),
      notes: task.notes.trim(),
      linkId: task.linkId.trim(),
    );
    final id = task.id.isEmpty ? _createId() : task.id;
    final newTask = SchoolTask(
      id: id,
      title: normalized.title,
      notes: normalized.notes,
      dueAt: normalized.dueAt,
      done: normalized.done,
      linkKind: normalized.linkKind,
      linkId: normalized.linkId,
      linkTitle: normalized.linkTitle,
      createdAt: normalized.createdAt ?? DateTime.now(),
    );
    _emit(_sortTasks([...state, newTask]));
    await _save();
    return newTask;
  }

  Future<void> updateTask(SchoolTask task) async {
    final updated = task.copyWith(
      title: task.title.trim(),
      notes: task.notes.trim(),
      linkId: task.linkId.trim(),
    );
    _emit(
      _sortTasks([
        for (final existing in state)
          existing.id == task.id ? updated : existing,
      ]),
    );
    await _save();
  }

  Future<void> toggleTask(String id) async {
    final task = this.task(id);
    if (task == null) return;
    await updateTask(task.copyWith(done: !task.done));
  }

  Future<void> removeTask(String id) async {
    if (state.every((task) => task.id != id)) return;
    _emit(state.where((task) => task.id != id).toList());
    await _save();
  }

  Future<void> restoreTasks(List<SchoolTask> tasks) async {
    _emit(_sortTasks(tasks));
    await _save();
  }

  Future<void> clearCompleted() async {
    if (state.every((task) => !task.done)) return;
    _emit(state.where((task) => !task.done).toList(growable: false));
    await _save();
  }

  void _emit(List<SchoolTask> tasks) {
    _normalized = tasks;
    emit(tasks);
  }

  /// Not done first, then the soonest due, then manual tasks without a due
  /// date. A long finished list never pushes the work that is still ahead.
  List<SchoolTask> _sortTasks(List<SchoolTask> tasks) {
    final sorted = [...tasks];
    sorted.sort((left, right) {
      final doneComparison = (left.done ? 1 : 0).compareTo(right.done ? 1 : 0);
      if (doneComparison != 0) return doneComparison;
      final leftDue = left.dueAt;
      final rightDue = right.dueAt;
      if (leftDue != null && rightDue != null) {
        final due = leftDue.compareTo(rightDue);
        if (due != 0) return due;
      } else if (leftDue != null) {
        return -1;
      } else if (rightDue != null) {
        return 1;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return sorted;
  }

  String _createId() {
    _generatedIds += 1;
    return 'task-${DateTime.now().microsecondsSinceEpoch}-$_generatedIds';
  }

  Future<void> _save() =>
      _prefs.setString(_key, SchoolTask.encodeList(_normalized));
}
