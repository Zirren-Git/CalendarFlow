import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/services/database.dart';

import 'snapshot.dart';

/// Builds the snapshot the home-screen widgets draw.
///
/// The widgets show what the user is about to do next, which is the same thing
/// the schedule tab and the alarm list show, so the snapshot is built from the
/// three cubits that already hold that data rather than fetched again. One
/// build serves every widget.
class WidgetSnapshotBuilder {
  const WidgetSnapshotBuilder({
    required this.database,
    required this.alarmCubit,
    required this.gtcCubit,
    required this.skola24Cubit,
    this.taskCubit,
  });

  final DatabaseService database;
  final AlarmCubit alarmCubit;
  final GtcCubit gtcCubit;
  final Skola24Cubit skola24Cubit;
  final TaskCubit? taskCubit;

  /// Builds a snapshot from everything currently known.
  Future<WidgetSnapshot> build({required DateTime now}) async {
    final skola24 = _skola24(now);
    final gtc = _gtc(now);
    final alarms = _alarms(now);
    final today = await _today(now);
    final tasks = _tasks(now);
    final freePeriods = _freePeriods(skola24.today, now);

    // The glance widget shows the next of anything, so the lesson, the test and
    // the alarm are put side by side with today's events and the earliest of
    // them all wins.
    final lesson = skola24.next;
    final test = gtc.next;
    final alarm = alarms.next;
    final nextEvent = _earliest(now, [today.next, lesson, test, alarm]);

    return WidgetSnapshot(
      generatedAt: now,
      nextEvent: nextEvent,
      nextLesson: lesson,
      nextTest: test,
      nextAlarm: alarm,
      todayEvents: today.entries,
      todayLessons: skola24.today,
      upcomingTests: gtc.upcoming,
      upcomingTasks: tasks,
      freePeriods: freePeriods,
    );
  }

  /// The lessons the timetable holds for [now] and the lesson after it.
  _Skola24Slice _skola24(DateTime now) {
    final today = <WidgetEntry>[];
    var next = _Nullable<WidgetEntry>();
    for (final day in skola24Cubit.state.scheduleDays) {
      for (final lesson in day.lessons) {
        if (lesson.end.isBefore(now)) continue;
        final entry = WidgetEntry(
          title: lesson.name,
          start: lesson.start,
          end: lesson.end,
          location: lesson.location,
          kind: 'lesson',
          color: lesson.color,
        );
        if (_sameDay(lesson.start, now)) today.add(entry);
        // The next lesson is the earliest that has not finished yet.
        if (next.value == null || entry.start.isBefore(next.value!.start)) {
          next = _Nullable(entry);
        }
      }
    }
    today.sort((left, right) => left.start.compareTo(right.start));
    return _Skola24Slice(
      today: _capped(WidgetSnapshot.maxTodayEntries, today),
      next: next.value,
    );
  }

  /// The tests for [now] and the ones coming.
  _GtcSlice _gtc(DateTime now) {
    final upcoming = <WidgetEntry>[];
    var next = _Nullable<WidgetEntry>();
    for (final day in gtcCubit.state.testDays) {
      for (final test in day.tests) {
        // A test has no time, so it is "still coming" for the whole of its day.
        final endOfDay = DateTime(
          test.date.year,
          test.date.month,
          test.date.day,
          23,
          59,
        );
        if (endOfDay.isBefore(now)) continue;
        final entry = WidgetEntry(
          title: test.name,
          start: test.date,
          kind: 'test',
        );
        upcoming.add(entry);
        if (next.value == null || entry.start.isBefore(next.value!.start)) {
          next = _Nullable(entry);
        }
      }
    }
    upcoming.sort((left, right) => left.start.compareTo(right.start));
    return _GtcSlice(
      upcoming: _capped(WidgetSnapshot.maxUpcomingTests, upcoming),
      next: next.value,
    );
  }

  /// The preparation tasks that still have a due moment or due day.
  List<WidgetEntry> _tasks(DateTime now) {
    final tasks = taskCubit?.state ?? const [];
    final entries = <WidgetEntry>[];
    for (final task in tasks) {
      if (task.done) continue;
      final due = task.dueAt;
      if (due == null) continue;
      final endOfDay = DateTime(due.year, due.month, due.day, 23, 59);
      if (endOfDay.isBefore(now)) continue;
      final start = due.isBefore(now) ? now : due;
      final subtitle = task.linkTitle.isNotEmpty ? task.linkTitle : task.notes;
      entries.add(
        WidgetEntry(
          title: task.title,
          start: start,
          end: endOfDay,
          kind: 'task',
          subtitle: subtitle,
        ),
      );
    }
    entries.sort((left, right) => left.start.compareTo(right.start));
    return _capped(WidgetSnapshot.maxTodayEntries, entries);
  }

  /// Gaps of at least twenty minutes between today's lessons.
  List<WidgetEntry> _freePeriods(List<WidgetEntry> today, DateTime now) {
    final entries = <WidgetEntry>[];
    for (var index = 0; index < today.length - 1; index++) {
      final start = today[index].end;
      final end = today[index + 1].start;
      if (start == null || !end.isAfter(start)) continue;
      if (end.difference(start).inMinutes < 20) continue;
      entries.add(
        WidgetEntry(title: 'Free period', start: start, end: end, kind: 'free'),
      );
    }
    return entries;
  }

  /// The next alarm on the countdown.
  _AlarmSlice _alarms(DateTime now) {
    var next = _Nullable<WidgetEntry>();
    for (final alarm in alarmCubit.state.alarms) {
      if (!alarm.isActive) continue;
      // An alarm that already rang is spent, so it is not "next".
      if (alarm.date.isBefore(now)) continue;
      final entry = WidgetEntry(
        title: alarm.title,
        start: alarm.date,
        kind: 'alarm',
      );
      if (next.value == null || entry.start.isBefore(next.value!.start)) {
        next = _Nullable(entry);
      }
    }
    return _AlarmSlice(next: next.value);
  }

  /// The user's own events for today.
  ///
  /// Cancelled and draft entries are left out, which is what the calendar does:
  /// a user who cancelled something does not want it back on their home screen,
  /// and a draft is not something they have agreed to yet.
  Future<_TodaySlice> _today(DateTime now) async {
    final items = await database.calendarItem.getCalendarItems(
      date: now,
      status: const [EventStatus.confirmed],
      categories: [CalendarItemCategory.none],
    );
    final entries = <WidgetEntry>[];
    for (final item in items) {
      final start = item.source.start;
      // An item with no start is a pending task, which has no time to place on
      // a widget's clock.
      if (start == null) continue;
      final end = item.source.end;
      if (start.isBefore(now) && (end == null || end.isBefore(now))) {
        // A widget shows what is still to come, not what already finished.
        continue;
      }
      if (!_sameDay(start, now)) continue;
      entries.add(
        WidgetEntry(
          title: item.source.name,
          start: start,
          end: end,
          location: item.source.location,
          kind: 'event',
        ),
      );
    }
    entries.sort((left, right) => left.start.compareTo(right.start));
    final capped = _capped(WidgetSnapshot.maxTodayEntries, entries);
    return _TodaySlice(
      entries: capped,
      next: capped.isEmpty ? null : capped.first,
    );
  }

  /// The earliest of [entries] that is not already over at [now].
  WidgetEntry? _earliest(DateTime now, List<WidgetEntry?> entries) {
    var earliest = _Nullable<WidgetEntry>();
    for (final entry in entries) {
      if (entry == null) continue;
      if (entry.effectiveEnd.isBefore(now)) continue;
      if (earliest.value == null ||
          entry.start.isBefore(earliest.value!.start)) {
        earliest = _Nullable(entry);
      }
    }
    return earliest.value;
  }
}

/// The next of everything, whichever kind it is.
final class _Skola24Slice {
  const _Skola24Slice({required this.today, required this.next});

  final List<WidgetEntry> today;
  final WidgetEntry? next;
}

final class _GtcSlice {
  const _GtcSlice({required this.upcoming, required this.next});

  final List<WidgetEntry> upcoming;
  final WidgetEntry? next;
}

final class _AlarmSlice {
  const _AlarmSlice({required this.next});

  final WidgetEntry? next;
}

final class _TodaySlice {
  const _TodaySlice({required this.entries, required this.next});

  final List<WidgetEntry> entries;
  final WidgetEntry? next;
}

/// A box for a value that may not be there yet, so the loop above can narrow.
final class _Nullable<T> {
  const _Nullable([this.value]);

  final T? value;
}

bool _sameDay(DateTime left, DateTime right) =>
    left.year == right.year &&
    left.month == right.month &&
    left.day == right.day;

/// Keeps at most [limit] entries, so a long day cannot make the snapshot
/// unbounded. The first entries are kept, because they are the earliest.
List<WidgetEntry> _capped(int limit, List<WidgetEntry> entries) =>
    entries.length <= limit ? entries : entries.take(limit).toList();
