import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flutter_test/flutter_test.dart';

GtcTestDay day(DateTime date, String id) => GtcTestDay(
  date: DateTime(date.year, date.month, date.day),
  tests: [
    GtcTest(
      activityId: id,
      upstreamId: id,
      date: DateTime(date.year, date.month, date.day),
      name: 'Test $id',
      description: '',
    ),
  ],
);

void main() {
  final now = DateTime(2026, 11, 29, 13, 45);
  final days = [
    day(DateTime(2026, 11, 20), 'past'),
    day(DateTime(2026, 11, 29), 'today'),
    day(DateTime(2026, 12, 3), 'future'),
  ];

  group('visibleGtcTestDays', () {
    test('past days are hidden by default', () {
      final shown = visibleGtcTestDays(days, showPast: false, now: now);
      expect(shown.map((d) => d.tests.single.activityId).toList(), [
        'today',
        'future',
      ]);
    });

    test("today's tests stay visible", () {
      final shown = visibleGtcTestDays(days, showPast: false, now: now);
      expect(
        shown.any((d) => d.date.day == now.day),
        isTrue,
        reason: 'a test due today is still ahead of the user for the whole day',
      );
    });

    test('past days appear when the setting is on', () {
      final shown = visibleGtcTestDays(days, showPast: true, now: now);
      expect(shown.map((d) => d.tests.single.activityId).toList(), [
        'past',
        'today',
        'future',
      ]);
    });

    test('the filter does not mutate the list it reads', () {
      visibleGtcTestDays(days, showPast: false, now: now);
      expect(days.length, 3);
      expect(
        days.map((d) => d.tests.single.activityId).contains('past'),
        isTrue,
      );
    });

    test('an empty timetable stays empty', () {
      expect(visibleGtcTestDays(const [], showPast: false, now: now), isEmpty);
    });

    test('a timetable of only past days is empty by default', () {
      final onlyPast = [
        day(DateTime(2026, 11, 20), 'a'),
        day(DateTime(2026, 11, 28, 23, 59), 'b'),
      ];
      expect(
        visibleGtcTestDays(onlyPast, showPast: false, now: now),
        isEmpty,
        reason: 'the users sees the empty state, not a list of old tests',
      );
      expect(visibleGtcTestDays(onlyPast, showPast: true, now: now).length, 2);
    });
  });

  test('the state the page reads holds every fetched day', () {
    final state = const GtcState(
      enabled: true,
      selectedClassCode: 'SA21A',
      intervalMinutes: 1440,
    ).copyWith(testDays: days);
    expect(state.testDays.length, 3);
    expect(
      visibleGtcTestDays(state.testDays, showPast: false, now: now).length,
      2,
    );
  });
}
