import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/service.dart' as schedule;
import 'package:flow_skola24/flow_skola24.dart';

/// One suggestion that a lesson teaches what a test asks for.
///
/// The result carries [matchedParts] so the UI can explain why the suggestion
/// was made instead of showing an unexplained connection.
class LessonTestMatch {
  const LessonTestMatch({
    required this.lesson,
    required this.test,
    required this.score,
    required this.reason,
    required this.matchedTeacher,
    required this.matchedParts,
  });

  final Skola24Lesson lesson;
  final GtcTest test;

  /// Confidence from 0 to 1. Higher is better.
  final double score;

  /// A short, stable explanation key: `teacher`, `subject`, or `teacher+subject`.
  final String reason;

  final bool matchedTeacher;

  /// Words that matched between the lesson and the test, without stop words.
  final List<String> matchedParts;
}

/// Matches school timetable lessons to GTC tests.
///
/// GTC and Skola24 are separate systems, so the only reliable bridge is the
/// descriptive text the two schedules already carry: the teacher name and the
/// subject/course parts of the title. The matcher is deliberately conservative:
/// it prefers a teacher match, and otherwise needs a distinctive non-generic
/// subject token to overlap.
List<LessonTestMatch> matchLessonsWithTests({
  required Iterable<Skola24Lesson> lessons,
  required Iterable<GtcTest> tests,
  double minimumScore = 0.3,
}) {
  final matches = <LessonTestMatch>[];
  for (final test in tests) {
    final testTeachers = _teacherCandidates(test);
    final testParts = _subjectTokens(_meaningfulTestText(test));
    for (final lesson in lessons) {
      final lessonTeacher = _normalize(lesson.teacher ?? '');
      final matchedTeacher = testTeachers.any(
        (candidate) => _teacherMatches(candidate, lessonTeacher),
      );
      final lessonParts = _subjectTokens(
        '${lesson.name ?? ''} ${lesson.blockName}',
      );
      final matchedParts = lessonParts
          .where(testParts.contains)
          .toList(growable: false);

      var score = 0.0;
      final reasons = <String>[];
      if (matchedTeacher) {
        score += 0.72;
        reasons.add('teacher');
      }
      if (matchedParts.isNotEmpty) {
        score += (matchedParts.length / 3).clamp(0.0, 0.46);
        reasons.add('subject');
      }

      if (score < minimumScore) continue;
      matches.add(
        LessonTestMatch(
          lesson: lesson,
          test: test,
          score: score.clamp(0.0, 1.0).toDouble(),
          reason: reasons.join('+'),
          matchedTeacher: matchedTeacher,
          matchedParts: matchedParts,
        ),
      );
    }
  }
  matches.sort((left, right) {
    final score = right.score.compareTo(left.score);
    if (score != 0) return score;
    final date = left.test.date.compareTo(right.test.date);
    if (date != 0) return date;
    return left.lesson.start.compareTo(right.lesson.start);
  });
  return matches;
}

/// The suggestions for one test, best first.
List<LessonTestMatch> matchesForTest({
  required GtcTest test,
  required Iterable<Skola24Lesson> lessons,
}) =>
    matchLessonsWithTests(lessons: lessons, tests: [test])
      ..retainWhere((match) => match.score >= 0.3);

/// Converts the schedule tab's lesson into the shape the matcher reads.
///
/// The app's schedule model keeps the teacher in [description] rather than as
/// its own field, so this is where that value is taken back out before matching.
Skola24Lesson matchableLesson(schedule.Skola24ScheduleLesson lesson) {
  final descriptionLines = lesson.description
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList(growable: false);
  final texts = <String>[lesson.name, ...descriptionLines];
  return Skola24Lesson(
    guidId: lesson.lessonGuid,
    texts: texts,
    start: lesson.start,
    end: lesson.end,
    dayOfWeekNumber: lesson.start.weekday,
  );
}

bool _teacherMatches(String candidate, String lessonTeacher) {
  if (candidate.isEmpty || lessonTeacher.isEmpty) return false;
  if (candidate == lessonTeacher) return true;
  final candidateTokens = _tokens(candidate);
  final lessonTokens = _tokens(lessonTeacher);
  if (candidateTokens.length == 1 && lessonTokens.length == 1) {
    return candidateTokens.first.startsWith(lessonTokens.first) ||
        lessonTokens.first.startsWith(candidateTokens.first);
  }
  return candidateTokens.any(lessonTokens.contains);
}

List<String> _teacherCandidates(GtcTest test) {
  final candidates = <String>[];
  if ((test.teacher ?? '').trim().isNotEmpty) {
    candidates.add(test.teacher!);
  }
  for (final line in test.description.split('\n')) {
    final normalized = _normalize(line).trim();
    if (normalized.startsWith('larares')) {
      candidates.add(normalized.substring(7).trim());
    }
  }
  return candidates;
}

String _meaningfulTestText(GtcTest test) =>
    '${test.name} ${test.description} ${test.teacher ?? ''}';

List<String> _subjectTokens(String text) =>
    _tokens(text).where(_isMeaningfulPart).toList(growable: false);

bool _isMeaningfulPart(String token) {
  if (token.length < 4) return false;
  const generic = <String>{
    'prov',
    'provet',
    'proven',
    'test',
    'testen',
    'tentamen',
    'tentamina',
    'examen',
    'inlamning',
    'inlamningen',
    'presentation',
    'presentationen',
    'uppsatsskrivning',
    'uppsats',
    'lektion',
    'lektionen',
    ' kurs',
    'kursen',
    'schema',
    'schemat',
    'school',
    'timetable',
    'larare',
    'registreringstidpunkt',
    'ovning',
    'ovningen',
  };
  return !generic.contains(token);
}

List<String> _tokens(String text) {
  final normalized = _normalize(text);
  return normalized
      .split(RegExp(r'[^a-z0-9]+'))
      .where((token) => token.isNotEmpty)
      .toList(growable: false);
}

/// Lower-cases and folds Swedish characters so `Å` and `A` compare equally.
String _normalize(String text) {
  final lower = text.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final character = String.fromCharCode(rune);
    switch (character) {
      case 'å':
      case 'á':
      case 'à':
      case 'ä':
      case 'â':
        buffer.write('a');
        break;
      case 'ö':
      case 'ø':
      case 'ó':
      case 'ò':
        buffer.write('o');
        break;
      case 'é':
      case 'è':
      case 'ë':
      case 'ê':
        buffer.write('e');
        break;
      case 'ü':
      case 'ú':
      case 'ù':
        buffer.write('u');
        break;
      case 'í':
      case 'ì':
        buffer.write('i');
        break;
      default:
        buffer.write(character);
    }
  }
  return buffer.toString();
}
