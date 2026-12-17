/// Maps what the services hold onto what the widgets draw.

/// The hub widgets take a value and keep none of it, so they can be drawn in a
/// test from a value built by hand. This file is the bridge: it turns the rows
/// the app stores into that value, and it turns nothing back, because every
/// write goes through the write paths that already exist.
library;

import 'package:flutter/material.dart';

import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/models/model.dart';
import '../../../models/school_task.dart';
import '../theme/brite_theme.dart';
import '../quick_add/brite_quick_add.dart';

import '../screens/brite_day_hub.dart';
import '../widgets/brite_inspector.dart';
import 'brite_flow_reader.dart';

/// One day of the hub, built from the cubits and the services.
class BriteHubBuilder {
  const BriteHubBuilder({
    required this.day,
    this.tasks = const <SchoolTask>[],
    this.flow = const BriteFlowDay(),
    this.reminders = const <BriteHubReminder>[],
    this.lessons = const <BriteHubLesson>[],
    this.tests = const <BriteHubTest>[],
    this.accent = briteMint,
  });

  /// The day the hub shows.
  final DateTime day;

  /// The preparation tasks the user keeps, from `TaskCubit`.
  final List<SchoolTask> tasks;

  /// The day's items, notes, people and places, from the services.
  final BriteFlowDay flow;

  /// The alarms of the day, from `AlarmCubit`.
  final List<BriteHubReminder> reminders;

  /// The lessons of the day, from `Skola24Cubit`.
  final List<BriteHubLesson> lessons;

  /// The published tests of the day, from `GtcCubit`.
  final List<BriteHubTest> tests;

  /// The pastel the tasks are drawn in.
  final Color accent;

  /// Builds what the day hub draws.
  BriteDayHubData build() {
    final taskEntries = <BriteHubTask>[];
    for (final task in _tasksOfDay()) {
      taskEntries.add(
        BriteHubTask(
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

    return BriteDayHubData(
      tasks: taskEntries,
      timeline: _timeline(),
      upcoming: _upcoming(),
      connections: _connections(),
      notes: <String>[
        for (final note in flow.notes) if (note.name.isNotEmpty) note.name,
      ],
    );
  }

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
  List<BriteTimelineEntry> _timeline() {
    final entries = <BriteTimelineEntry>[];
    for (final item in flow.items) {
      final start = item.main.start;
      if (start == null) continue;
      if (!_isSameDay(start, day)) continue;
      entries.add(
        BriteTimelineEntry(
          hour: start.hour,
          title: item.main.name.isEmpty ? 'Busy' : item.main.name,
          subtitle: item.sub?.name,
          start: start,
          color: briteSky,
        ),
      );
    }
    for (final lesson in lessons) {
      entries.add(
        BriteTimelineEntry(
          hour: lesson.start.hour,
          title: lesson.title,
          subtitle: lesson.location,
          start: lesson.start,
          color: britePeach,
        ),
      );
    }
    for (final test in tests) {
      entries.add(
        BriteTimelineEntry(
          hour: test.start.hour,
          title: test.title,
          start: test.start,
          color: briteRose,
        ),
      );
    }
    for (final reminder in reminders) {
      entries.add(
        BriteTimelineEntry(
          hour: reminder.start.hour,
          title: reminder.title,
          start: reminder.start,
          color: briteLavender,
        ),
      );
    }
    for (final task in tasks) {
      final due = task.dueAt;
      if (due == null || task.done) continue;
      if (!_isSameDay(due, day)) continue;
      entries.add(
        BriteTimelineEntry(
          hour: due.hour,
          title: task.title,
          start: due,
          color: briteMint,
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
  List<BriteUpcomingEntry> _upcoming() => <BriteUpcomingEntry>[
    for (final item in flow.upcoming)
      BriteUpcomingEntry(
        title: item.main.name,
        when: _shortDate(item.main.start),
        color: briteSky,
      ),
  ];

  /// The people and the places the hub offers a link to.
  List<BriteConnection> _connections() => <BriteConnection>[
    for (final user in flow.people) if (user.name.isNotEmpty)
      BriteConnection(name: user.name, detail: user.description, color: briteLavender),
    for (final place in flow.places) if (place.name.isNotEmpty)
      BriteConnection(name: place.name, detail: place.description, color: briteMint),
  ];

  static String _shortDate(DateTime? date) =>
      date == null ? '' : '${date.day}/${date.month}';

  /// The inspector for one item, so a tap on the hub shows its metadata.
  static BriteInspectorItem inspectorFor(
    SourcedConnectedModel<CalendarItem, Event?> item, {
    required SourceContext context,
  }) {
    final calendar = item.main;
    final detail = calendar is RepeatingCalendarItem
        ? _recurrenceText(calendar)
        : null;
    return BriteInspectorItem(
      title: calendar.name,
      subtitle: context.dateLabel(calendar.start),
      kind: calendar.start == null
          ? BriteQuickAddKind.task
          : BriteQuickAddKind.event,
      notes: calendar.description.isEmpty ? null : calendar.description,
      places: calendar.location.isEmpty ? const <String>[] : <String>[calendar.location],
      recurrence: detail,
      source: context.sourceFor(item.source),
      accent: briteSky,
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
  BriteInspectorSource? sourceFor(String key) {
    final name = sourceNames[key];
    if (name == null || name.isEmpty) return null;
    return BriteInspectorSource(name: name, url: sourceUrls[key]);
  }
}

/// One alarm of the day.
class BriteHubReminder {
  const BriteHubReminder({required this.start, required this.title});

  final DateTime start;
  final String title;
}

/// One lesson of the day.
class BriteHubLesson {
  const BriteHubLesson({
    required this.start,
    required this.title,
    this.location = '',
  });

  final DateTime start;
  final String title;
  final String location;
}

/// One published test of the day.
class BriteHubTest {
  const BriteHubTest({required this.start, required this.title});

  final DateTime start;
  final String title;
}

/// The options the quick-add sheet offers.
class BriteQuickAddChoices {
  const BriteQuickAddChoices({
    this.groups = const <BriteQuickAddOption>[],
    this.places = const <BriteQuickAddOption>[],
    this.people = const <BriteQuickAddOption>[],
  });

  /// The hubs and groups the item can belong to.
  final List<BriteQuickAddOption> groups;

  /// The places the item can be linked to.
  final List<BriteQuickAddOption> places;

  /// The people the item can be linked to.
  final List<BriteQuickAddOption> people;

  /// Reads the choices from the services, for the hub and the shell.
  static Future<BriteQuickAddChoices> read(
    BriteFlowReader reader,
  ) async {
    final day = await reader.readDay(DateTime.now());
    return BriteQuickAddChoices(
      places: <BriteQuickAddOption>[
        for (final place in day.places) if (place.name.isNotEmpty)
          BriteQuickAddOption(id: briteIdText(place.id), label: place.name),
      ],
      people: <BriteQuickAddOption>[
        for (final user in day.people) if (user.name.isNotEmpty)
          BriteQuickAddOption(id: briteIdText(user.id), label: user.name),
      ],
    );
  }
}
