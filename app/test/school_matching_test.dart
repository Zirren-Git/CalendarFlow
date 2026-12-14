import 'package:flow/api/school_matching.dart';
import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow_skola24/flow_skola24.dart';
import 'package:flutter_test/flutter_test.dart';

Skola24Lesson lesson({
  required String guid,
  required String title,
  String teacher = '',
  String room = '',
  String lessonStart = '2026-11-30T08:10:00',
}) => Skola24Lesson(
  guidId: guid,
  texts: [
    if (title.isNotEmpty) title,
    if (teacher.isNotEmpty) teacher,
    if (room.isNotEmpty) room,
  ],
  start: DateTime.parse(lessonStart),
  end: DateTime.parse(lessonStart).add(const Duration(hours: 2)),
  dayOfWeekNumber: 1,
);

GtcTest gtcTest({
  required String activityId,
  required String title,
  String teacher = '',
  String description = 'Prov',
  DateTime? date,
}) => GtcTest(
  activityId: activityId,
  upstreamId: activityId,
  date: date ?? DateTime(2026, 12, 4),
  name: title,
  description: description,
  teacher: teacher,
);

void main() {
  test('a teacher match is suggested', () {
    final matches = matchLessonsWithTests(
      lessons: [
        lesson(guid: 'mat', title: 'Matematik', teacher: 'ElBe', room: 'T27'),
        lesson(guid: 'sve', title: 'Svenska', teacher: 'SuLi'),
      ],
      tests: [
        gtcTest(
          activityId: 'a1',
          title: 'Matematik prov',
          teacher: 'ElBe',
          description: 'Prov\nMatematik\nLärare: ElBe',
        ),
      ],
    );

    expect(matches, hasLength(1));
    expect(matches.single.matchedTeacher, isTrue);
    expect(matches.single.reason, contains('teacher'));
  });

  test('a distinctive subject match works without a teacher', () {
    final matches = matchLessonsWithTests(
      lessons: [
        lesson(guid: 'fys', title: 'Fysik'),
        lesson(guid: 'idr', title: 'Idrott'),
      ],
      tests: [
        gtcTest(
          activityId: 'a1',
          title: 'Fysik inlämning',
          description: 'Inlämning\nFysik',
        ),
      ],
    );

    expect(matches, hasLength(1));
    expect(matches.single.lesson.guidId, 'fys');
    expect(matches.single.matchedTeacher, isFalse);
  });

  test('generic test labels do not match every subject', () {
    final matches = matchLessonsWithTests(
      lessons: [
        lesson(guid: 'eng', title: 'Engelska'),
        lesson(guid: 'sve', title: 'Svenska'),
      ],
      tests: [
        gtcTest(activityId: 'a1', title: 'Tentamen', description: 'Tentamen'),
      ],
    );

    expect(matches, isEmpty);
  });

  test('Swedish characters are folded for matching', () {
    final matches = matchLessonsWithTests(
      lessons: [lesson(guid: 'kemi', title: 'Kemi ÅÄÖ')],
      tests: [
        gtcTest(
          activityId: 'a1',
          title: 'Kemi AaAaOe prov',
          description: 'Prov\nKemi ÅÄÖ',
        ),
      ],
    );

    expect(matches, isNotEmpty);
  });
}
