import 'package:flow/api/school_year.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flutter_test/flutter_test.dart';

/// One lesson whose only relevant facts are its start and end.
({DateTime start, DateTime end}) _lesson(DateTime day) =>
    (start: day, end: day.add(const Duration(hours: 1)));

/// The Monday of ISO week [week] in ISO year [year].
DateTime _monday(int year, int week) {
  final fourthOfJanuary = DateTime.utc(year, 1, 4);
  final firstMonday = fourthOfJanuary.subtract(
    Duration(days: fourthOfJanuary.weekday - 1),
  );
  return firstMonday.add(Duration(days: (week - 1) * 7));
}

/// Lessons in the given ISO weeks, given as [year, week] pairs.
///
/// The weeks are named explicitly, because a timetable that crosses the new
/// year is exactly the case the week numbering makes ambiguous.
List<({DateTime start, DateTime end})> _weeks(List<(int, int)> weeks) =>
    [for (final (year, week) in weeks) _lesson(_monday(year, week))];

void main() {
  group('deriveSchoolYear', () {
    test('an empty timetable derives nothing', () {
      final year = deriveSchoolYear(const []);
      expect(year.isEmpty, isTrue);
      expect(year.terms, isEmpty);
    });

    test('one run of weeks is one term', () {
      final year = deriveSchoolYear(_weeks([(2025, 10), (2025, 11), (2025, 12), (2025, 13)]));

      expect(year.isEmpty, isFalse);
      expect(year.terms, hasLength(1));
      expect(year.start, DateTime.utc(2025, 3, 3));
      expect(year.end, DateTime.utc(2025, 3, 28));
      expect(year.terms.single.weeks, 4);
    });

    test('two or more empty weeks split the year into terms', () {
      final year = deriveSchoolYear(_weeks([(2025, 49), (2025, 50), (2025, 51), (2026, 2)]));

      expect(year.terms, hasLength(2));
      expect(year.terms.first.start, _monday(2025, 49));
      expect(
        year.terms.first.end,
        _monday(2025, 51).add(const Duration(days: 4)),
      );
      expect(year.terms.last.start, _monday(2026, 2));
      expect(year.start, year.terms.first.start);
      expect(year.end, year.terms.last.end);
    });

    test('one empty week stays inside the term', () {
      final year = deriveSchoolYear(_weeks([(2025, 10), (2025, 11), (2025, 13)]));

      expect(year.terms, hasLength(1));
      expect(year.terms.single.start, _monday(2025, 10));
      expect(
        year.terms.single.end,
        _monday(2025, 13).add(const Duration(days: 4)),
      );
    });

    test('a timetable crossing the year boundary stays one term', () {
      final year = deriveSchoolYear(_weeks([(2024, 51), (2024, 52), (2025, 1)]));

      expect(year.terms, hasLength(1));
      expect(year.terms.single.start, _monday(2024, 51));
      expect(
        year.terms.single.end,
        _monday(2025, 1).add(const Duration(days: 4)),
      );
    });

    test('the week-year of a late December lesson is the new year', () {
      // 2024-12-31 is the Tuesday of ISO week 1 of 2025.
      final year = deriveSchoolYear([
        _lesson(DateTime.utc(2024, 12, 31)),
      ]);

      expect(year.terms, hasLength(1));
      expect(year.terms.single.start, DateTime.utc(2024, 12, 30));
      expect(year.terms.single.end, DateTime.utc(2025, 1, 3));
    });

    test('lessons inside one week all fall in the same term', () {
      final monday = _monday(2025, 10);
      final year = deriveSchoolYear([
        _lesson(monday),
        _lesson(monday.add(const Duration(days: 1))),
        _lesson(monday.add(const Duration(days: 4))),
      ]);

      expect(year.terms, hasLength(1));
      expect(year.weeks, 1);
    });
  });

  group('schoolYearEvents', () {
    test('an empty year adds nothing', () {
      expect(
        schoolYearEvents(
          SchoolYear.empty(),
          startName: 'Skolaret borjar',
          endName: 'Skolaret slutar',
        ),
        isEmpty,
      );
    });

    test('the start and the end of the year each get a whole-day item', () {
      final events = schoolYearEvents(
        deriveSchoolYear(_weeks([(2025, 10), (2025, 11)])),
        startName: 'School year starts',
        endName: 'School year ends',
      );

      expect(events, hasLength(2));
      final start = events.first;
      final end = events.last;
      expect(start, isA<FixedCalendarItem>());
      expect(start.name, 'School year starts');
      expect(start.start, DateTime.utc(2025, 3, 3));
      expect(start.end, DateTime.utc(2025, 3, 3));
      expect(end.name, 'School year ends');
      expect(end.start, DateTime.utc(2025, 3, 14));
      expect(end.end, DateTime.utc(2025, 3, 14));
    });

    test('the identifiers are stable and differ between the two items', () {
      final events = schoolYearEvents(
        deriveSchoolYear(_weeks([(2025, 10), (2025, 11)])),
        startName: 'Start',
        endName: 'End',
      );

      final startId = events.first.id;
      final endId = events.last.id;
      expect(startId, isNotNull);
      expect(startId, isNot(equals(endId)));

      // A second call for the same year gives the same identifiers, which is
      // what makes writing them a second time an update instead of a copy.
      final again = schoolYearEvents(
        deriveSchoolYear(_weeks([(2025, 10), (2025, 11)])),
        startName: 'Start',
        endName: 'End',
      );
      expect(again.first.id, equals(startId));
      expect(again.last.id, equals(endId));
    });

    test('the identifiers do not change when the language does', () {
      final swedish = schoolYearEvents(
        deriveSchoolYear(_weeks([(2025, 10), (2025, 11)])),
        startName: 'Skolaret borjar',
        endName: 'Skolaret slutar',
      );
      final english = schoolYearEvents(
        deriveSchoolYear(_weeks([(2025, 10), (2025, 11)])),
        startName: 'School year starts',
        endName: 'School year ends',
      );

      // Same school year, same identifiers, different titles.
      expect(swedish.first.id, equals(english.first.id));
      expect(swedish.last.id, equals(english.last.id));
    });
  });
}



