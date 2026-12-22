/// Maps what the services hold onto what the widgets draw.

/// The hub widgets take a value and keep none of it, so they can be drawn in a
/// test from a value built by hand. This file is the bridge: it turns the rows
/// the app stores into that value, and it turns nothing back, because every
/// write goes through the write paths that already exist.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/models/model.dart';
import '../../../models/school_task.dart';
import '../theme/planner_theme.dart';
import '../quick_add/planner_quick_add.dart';

import '../screens/planner_day_hub.dart';
import '../widgets/planner_inspector.dart';
import 'planner_flow_reader.dart';

/// One day of the hub, built from the cubits and the services.
class PlannerHubBuilder {
  const PlannerHubBuilder({
    required this.day,
    this.tasks = const <SchoolTask>[],
    this.flow = const PlannerFlowDay(),
    this.reminders = const <PlannerHubReminder>[],
    this.lessons = const <PlannerHubLesson>[],
    this.tests = const <PlannerHubTest>[],
    this.accent = plannerMint,
  });

  /// The day the hub shows.
  final DateTime day;

  /// The preparation tasks the user keeps, from `TaskCubit`.
  final List<SchoolTask> tasks;

  /// The day's items, notes, people and places, from the services.
  final PlannerFlowDay flow;

  /// The alarms of the day, from `AlarmCubit`.
  final List<PlannerHubReminder> reminders;

  /// The lessons of the day, from `Skola24Cubit`.
  final List<PlannerHubLesson> lessons;

  /// The published tests of the day, from `GtcCubit`.
  final List<PlannerHubTest> tests;

  /// The pastel the tasks are drawn in.
  final Color accent;

  /// Builds what the day hub draws.
  PlannerDayHubData build() {
    final taskEntries = <PlannerHubTask>[];
    for (final task in _tasksOfDay()) {
      taskEntries.add(
        PlannerHubTask(
          id: task.id,
          title: task.title,
          done: task.done,
          overdue: _isOverdue(task),
          dueLabel: _dueLabel(task),
          groupLabel: task.linkTitle.isEmpty ? null : task.linkTitle,
          color: accent,
        ),
      );
    }

    return PlannerDayHubData(
      tasks: taskEntries,
      timeline: _timeline(),
      upcoming: _upcoming(),
      connections: _connections(),
      notes: <String>[
        for (final note in flow.notes) if (note.name.isNotEmpty) note.name,
      ],
      weeklyBars: _weeklyBars(),
      heatDays: _heatDays(),
    );
  }


  /// One bar per day of the current week: the share of the tasks due that
  /// day which is already done.
  List<PlannerBarEntry> _weeklyBars() {
    final monday = DateTime.now().subtract(
      Duration(days: DateTime.now().weekday - 1),
    );
    return <PlannerBarEntry>[
      for (var offset = 0; offset < 7; offset++)
        _barFor(monday.add(Duration(days: offset))),
    ];
  }

  PlannerBarEntry _barFor(DateTime date) {
    final due = _tasksDueOn(date);
    final done = due.where((task) => task.done).length;
    return PlannerBarEntry(
      label: DateFormat.E().format(date),
      ratio: due.isEmpty ? 0 : done / due.length,
      done: done,
      total: due.length,
    );
  }

  /// One square per day over the last twelve weeks, oldest first.
  List<PlannerHeatDay> _heatDays() {
    final today = DateTime.now();
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final start = monday.subtract(Duration(days: 7 * 11));
    return <PlannerHeatDay>[
      for (
        var offset = 0;
        offset <= today.difference(start).inDays;
        offset++
      )
        _heatFor(start.add(Duration(days: offset)), today),
    ];
  }

  PlannerHeatDay _heatFor(DateTime date, DateTime today) {
    if (date.isAfter(today)) return PlannerHeatDay(date: date);
    final due = _tasksDueOn(date);
    if (due.isEmpty) return PlannerHeatDay(date: date);
    final done = due.where((task) => task.done).length;
    return PlannerHeatDay(date: date, ratio: done / due.length);
  }

  List<SchoolTask> _tasksDueOn(DateTime date) => tasks.where((task) {
    final due = task.dueAt;
    return due != null && _isSameDay(due, date);
  }).toList();

  /// The tasks of [day]: the ones due that day, the overdue ones, and the
  /// undated ones, because an undated task is a "sometime" job that belongs to
  /// today and to no other day.
  List<SchoolTask> _tasksOfDay() => tasks.where((task) {
    final due = task.dueAt;
    if (due == null) return _isToday(day);
    return _isSameDay(due, day) || _isOverdue(task);
  }).toList();

  bool _isToday(DateTime date) => _isSameDay(date, DateTime.now());

  bool _isSameDay(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  bool _isOverdue(SchoolTask task) {
    final due = task.dueAt;
    if (due == null) return false;
    if (_isSameDay(due, DateTime.now())) return false;
    return due.isBefore(DateTime.now());
  }

  String? _dueLabel(SchoolTask task) {
    final due = task.dueAt;
    if (due == null) return null;
    return '${due.day}/${due.month}';
  }

  /// One schedule for the day: the lessons, the tests, the reminders, the
  /// events and the time-blocked tasks.
  ///
  /// A time-blocked task and an event of the same hour read as one schedule,
  /// which is the whole point of blending them.
  List<PlannerTimelineEntry> _timeline() {
    final entries = <PlannerTimelineEntry>[];
    for (final item in flow.items) {
      final start = item.main.start;
      if (start == null) continue;
      if (!_isSameDay(start, day)) continue;
      entries.add(
        PlannerTimelineEntry(
          hour: start.hour,
          title: item.main.name.isEmpty ? 'Busy' : item.main.name,
          subtitle: item.sub?.name,
          start: start,
          color: plannerSky,
        ),
      );
    }
    for (final lesson in lessons) {
      entries.add(
        PlannerTimelineEntry(
          hour: lesson.start.hour,
          title: lesson.title,
          subtitle: lesson.location,
          start: lesson.start,
          color: plannerPeach,
        ),
      );
    }
    for (final test in tests) {
      entries.add(
        PlannerTimelineEntry(
          hour: test.start.hour,
          title: test.title,
          start: test.start,
          color: plannerRose,
        ),
      );
    }
    for (final reminder in reminders) {
      entries.add(
        PlannerTimelineEntry(
          hour: reminder.start.hour,
          title: reminder.title,
          start: reminder.start,
          color: plannerLavender,
        ),
      );
    }
    for (final task in tasks) {
      final due = task.dueAt;
      if (due == null || task.done) continue;
      if (!_isSameDay(due, day)) continue;
      entries.add(
        PlannerTimelineEntry(
          hour: due.hour,
          title: task.title,
          start: due,
          color: plannerMint,
          isTask: true,
        ),
      );
    }
    entries.sort((left, right) {
      final leftStart = left.start;
      final rightStart = right.start;
      if (leftStart == null && rightStart == null) return 0;
      if (leftStart == null) return 1;
      if (rightStart == null) return -1;
      return leftStart.compareTo(rightStart);
    });
    return entries;
  }

  /// What is coming, for the connections module.
  List<PlannerUpcomingEntry> _upcoming() => <PlannerUpcomingEntry>[
    for (final item in flow.upcoming)
      PlannerUpcomingEntry(
        title: item.main.name,
        when: _shortDate(item.main.start),
        color: plannerSky,
      ),
  ];

  /// The people the hub offers a link to.
  ///
  /// Places are left out on purpose: they belong to the schedule context, so
  /// they are not drawn on the hub.
  List<PlannerConnection> _connections() => <PlannerConnection>[
    for (final user in flow.people) if (user.name.isNotEmpty)
      PlannerConnection(name: user.name, detail: user.description, color: plannerLavender),
  ];

  static String _shortDate(DateTime? date) =>
      date == null ? '' : '${date.day}/${date.month}';

  /// The inspector for one item, so a tap on the hub shows its metadata.
  static PlannerInspectorItem inspectorFor(
    SourcedConnectedModel<CalendarItem, Event?> item, {
    required SourceContext context,
  }) {
    final calendar = item.main;
    final detail = calendar is RepeatingCalendarItem
        ? _recurrenceText(calendar)
        : null;
    return PlannerInspectorItem(
      title: calendar.name,
      subtitle: context.dateLabel(calendar.start),
      kind: calendar.start == null
          ? PlannerQuickAddKind.task
          : PlannerQuickAddKind.event,
      notes: calendar.description.isEmpty ? null : calendar.description,
      places: calendar.location.isEmpty ? const <String>[] : <String>[calendar.location],
      recurrence: detail,
      source: context.sourceFor(item.source),
      accent: plannerSky,
    );
  }

  static String _recurrenceText(RepeatingCalendarItem item) {
    final type = switch (item.repeatType) {
      RepeatType.daily => 'day',
      RepeatType.weekly => 'week',
      RepeatType.monthly => 'month',
      RepeatType.yearly => 'year',
    };
    final every = item.interval <= 1 ? '' : 'every ${item.interval} ';
    return 'Repeats $every$type';
  }
}

/// Where the inspector takes the lines it shows beside the item.
class SourceContext {
  const SourceContext({
    this.sourceNames = const <String, String>{},
    this.sourceUrls = const <String, String>{},
  });

  /// The source name per source key, from the remote the user configured.
  final Map<String, String> sourceNames;

  /// The source address per source key.
  final Map<String, String> sourceUrls;

  /// The line a date is shown as.
  String dateLabel(DateTime? date) => date == null ? '' : '$date';

  /// The CalDAV details of a source, or null for the user's own.
  PlannerInspectorSource? sourceFor(String key) {
    final name = sourceNames[key];
    if (name == null || name.isEmpty) return null;
    return PlannerInspectorSource(name: name, url: sourceUrls[key]);
  }
}

/// One alarm of the day.
class PlannerHubReminder {
  const PlannerHubReminder({required this.start, required this.title});

  final DateTime start;
  final String title;
}

/// One lesson of the day.
class PlannerHubLesson {
  const PlannerHubLesson({
    required this.start,
    required this.title,
    this.location = '',
  });

  final DateTime start;
  final String title;
  final String location;
}

/// One published test of the day.
class PlannerHubTest {
  const PlannerHubTest({required this.start, required this.title});

  final DateTime start;
  final String title;
}

/// The options the quick-add sheet offers.
class PlannerQuickAddChoices {
  const PlannerQuickAddChoices({
    this.groups = const <PlannerQuickAddOption>[],
    this.places = const <PlannerQuickAddOption>[],
    this.people = const <PlannerQuickAddOption>[],
  });

  /// The hubs and groups the item can belong to.
  final List<PlannerQuickAddOption> groups;

  /// The places the item can be linked to.
  final List<PlannerQuickAddOption> places;

  /// The people the item can be linked to.
  final List<PlannerQuickAddOption> people;

  /// Reads the choices from the services, for the hub and the shell.
  static Future<PlannerQuickAddChoices> read(
    PlannerFlowReader reader,
  ) async {
    final day = await reader.readDay(DateTime.now());
    return PlannerQuickAddChoices(
      places: <PlannerQuickAddOption>[
        for (final place in day.places) if (place.name.isNotEmpty)
          PlannerQuickAddOption(id: plannerIdText(place.id), label: place.name),
      ],
      people: <PlannerQuickAddOption>[
        for (final user in day.people) if (user.name.isNotEmpty)
          PlannerQuickAddOption(id: plannerIdText(user.id), label: user.name),
      ],
    );
  }
}
