/// When the school year runs, worked out from a class's own timetable.
///
/// The school publishes the start and end of its school year, but it publishes
/// one set of dates for the whole school, and a class whose timetable starts a
/// week later than another's is told it starts with everyone else. So the dates
/// are derived from the timetable itself: the first week a class actually has
/// lessons in, and the last, with the terms between them found by the gaps.
library;

import 'dart:typed_data';

import 'package:flow_api/models/event/item/model.dart';

/// One run of weeks a class has lessons in.
class SchoolTerm {
  const SchoolTerm({required this.start, required this.end});

  /// First Monday of the term.
  final DateTime start;

  /// Last Friday of the term.
  final DateTime end;

  /// How many weeks the term spans.
  int get weeks => end.difference(start).inDays ~/ 7 + 1;
}

/// The school year a class's timetable describes.
class SchoolYear {
  const SchoolYear({
    required this.start,
    required this.end,
    required this.terms,
  });

  /// A year with no timetable behind it: nothing to show and nothing to add.
  SchoolYear.empty()
    : start = DateTime.utc(1970),
      end = DateTime.utc(1970),
      terms = const [];

  /// First Monday of the school year.
  final DateTime start;

  /// Last Friday of the school year.
  final DateTime end;

  /// The terms the year is made of, oldest first.
  final List<SchoolTerm> terms;

  /// Whether any timetable was found to derive this from.
  bool get isEmpty => !start.isBefore(end);

  /// How many weeks the timetable covers.
  int get weeks => end.difference(start).inDays ~/ 7 + 1;

}

/// One ISO week a class has lessons in.
typedef _LessonWeek = ({int week, int year});

/// Derives the school year a timetable describes.
///
/// [lessons] is the whole fetched timetable, which is what the app already
/// holds after a sync: no extra request is made, so the answer is per class
/// rather than one answer for the whole school.
///
/// The weeks are read as ISO weeks, because that is the numbering the school
/// itself publishes. A gap of one week between two weeks that carry lessons is
/// read as part of the term: a single empty week happens over a short holiday, a
/// public holiday, or an examination week. A gap of two or more is read as a
/// term break, which is what splits the year into terms.
SchoolYear deriveSchoolYear(
  Iterable<({DateTime start, DateTime end})> lessons,
) {
  final weeks = <_LessonWeek>{};
  for (final lesson in lessons) {
    final day = DateTime.utc(
      lesson.start.year,
      lesson.start.month,
      lesson.start.day,
    );
    // The Thursday of the same week, whose year is the ISO week-year.
    final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
    final firstThursday = DateTime.utc(thursday.year, 1, 4);
    final firstMonday = firstThursday.subtract(
      Duration(days: firstThursday.weekday - 1),
    );
    weeks.add((
      week: thursday.difference(firstMonday).inDays ~/ 7 + 1,
      year: thursday.year,
    ));
  }

  // Not const-constructed: `DateTime.utc` is not a const constructor, so a
  // const invocation here is a compile error.
  if (weeks.isEmpty) return SchoolYear.empty();

  // Ordered by their Monday, which the week-year and the week number together
  // give, because a week-year alone is not enough when the timetable crosses a
  // year boundary.
  final ordered = weeks.toList()
    ..sort((left, right) {
      final comparison = left.year.compareTo(right.year);
      if (comparison != 0) return comparison;
      return left.week.compareTo(right.week);
    });

  final runs = <List<_LessonWeek>>[<_LessonWeek>[]];
  for (var index = 0; index < ordered.length; index++) {
    if (index > 0 &&
        // Two or more empty weeks split the year. `_weeksApart` counts the
        // empty weeks plus one, so a term break is three weeks apart.
        _weeksApart(ordered[index - 1], ordered[index]) > 2) {
      runs.add(<_LessonWeek>[]);
    }
    runs.last.add(ordered[index]);
  }

  final terms = <SchoolTerm>[
    for (final run in runs)
      SchoolTerm(start: _mondayOf(run.first), end: _fridayOf(run.last)),
  ];

  return SchoolYear(
    start: terms.first.start,
    end: terms.last.end,
    terms: List<SchoolTerm>.unmodifiable(terms),
  );
}

/// The calendar items a school year adds to the calendar.
///
/// The year's start and end each get a whole-day item, so the calendar shows
/// them the way it shows any other day-long entry. The terms are not written:
/// the user asked for the year, and a term's boundaries are already visible in
/// the timetable as the weeks that have lessons.
///
/// [startName] and [endName] are the titles the calendar shows, so they come
/// from the interface language. [stableItemId] keys them by identity, not by
/// name, which is what makes writing them more than once safe.
List<CalendarItem> schoolYearEvents(
  SchoolYear year, {
  required String startName,
  required String endName,
}) {
  if (year.isEmpty) return const [];
  return <CalendarItem>[
    FixedCalendarItem(
      id: stableItemId('calendarflow:school-year:start'),
      name: startName,
      start: year.start,
      end: year.start,
      color: schoolYearItemColor,
    ),
    FixedCalendarItem(
      id: stableItemId('calendarflow:school-year:end'),
      name: endName,
      start: year.end,
      end: year.end,
      color: schoolYearItemColor,
    ),
  ];
}

int _weeksApart(_LessonWeek left, _LessonWeek right) =>
    _mondayOf(right).difference(_mondayOf(left)).inDays ~/ 7;

DateTime _mondayOf(_LessonWeek week) {
  final fourthOfJanuary = DateTime.utc(week.year, 1, 4);
  final firstMonday = fourthOfJanuary.subtract(
    Duration(days: fourthOfJanuary.weekday - 1),
  );
  return firstMonday.add(Duration(days: (week.week - 1) * 7));
}

DateTime _fridayOf(_LessonWeek week) =>
    _mondayOf(week).add(const Duration(days: 4));

/// Colour the school-year items are shown in, as `#RRGGBB`.
///
/// The school year is not a lesson, so it does not borrow the colour of a
/// subject. It uses the same violet accent as the rest of the theme.
const schoolYearItemColor = '#8B5CF6';

/// An identifier for an item this library writes, stable across runs.
///
/// The items are looked up by identifier rather than by name, because the
/// names come from the interface language. That keeps the write idempotent:
/// the same entry is updated instead of being added again every time the user
/// asks for the school year, and switching language does not duplicate them.
Uint8List stableItemId(String key) {
  // A 31-fold rolling hash. The intermediate values stay below 2^53, so the
  // result is the same on the web as it is on a device: the identifier is
  // stored in the database and must not change between platforms.
  var value = 0;
  for (final unit in key.codeUnits) {
    value = (value * 31 + unit) & 0x7FFFFFFF;
  }
  // The first byte carries the sign bit, which the hash above cannot set.
  return Uint8List.fromList([
    for (var index = 0; index < 16; index++)
      ((value >> ((index % 4) * 8)) ^ (0x5A + index * 31)) & 0xFF,
  ]);
}
