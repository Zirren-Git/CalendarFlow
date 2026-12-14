import 'dart:convert';

import 'package:flow_skola24/flow_skola24.dart';
import 'package:test/test.dart';

const _host = 'goteborgstekniskacollege.skola24.se';
const _school = 'Göteborgs Tekniska College';
const _unitGuid = 'NTgyZjI4YTItNzdhOS1mMzQ0LTgwMzktZGU3ZGEyOTAxNjQ3';
const _schoolYearGuid = '7fb3d52e-d0e8-4666-87c8-9c18256c5537';
// T1cs from the live class list.
const _t1csGuid = 'ZTA1ZWE2YzYtMDI2YS1mNGMzLWFhZDEtODIwNjFjMjQ2OTZh';

/// Real `lessonInfo` payload captured from the live site on 2026-11-25.
const _lessonInfoJson = '''
[
  {
    "guidId": "ZGQ1MGIxZDMtMDM2MS1mNTRiLWJiYjEtMGQzODM0ZTY4MjA0",
    "texts": ["JOKERTID", "", "TB-studietorget"],
    "timeStart": "08:10:00",
    "timeEnd": "11:30:00",
    "dayOfWeekNumber": 1,
    "blockName": ""
  },
  {
    "guidId": "Yjk3Y2Q1M2ItMDAyNS1mNDkxLTgzMzEtMWQ2YTIwYWFhZjdk",
    "texts": ["Svenska som andrasprk", "SUL", "T11"],
    "timeStart": "12:30:00",
    "timeEnd": "15:50:00",
    "dayOfWeekNumber": 1,
    "blockName": ""
  }
]
''';

void main() {
  group('parseSkola24Scope', () {
    test('reads the scope attribute of the widget element', () {
      const html =
          '<html><body>'
          '<nova-widget identifier="x" entry="y" scope="8a22163c-8662-4535-9050-bc5e1923df48">'
          '</nova-widget></body></html>';
      expect(parseSkola24Scope(html), '8a22163c-8662-4535-9050-bc5e1923df48');
    });

    test('returns null when the page has no widget scope', () {
      expect(parseSkola24Scope('<html><body>nothing</body></html>'), isNull);
    });
  });

  group('class codes', () {
    test('accepts ordinary and Unicode codes', () {
      expect(isValidSkola24ClassCode('T1cs'), isTrue);
      expect(isValidSkola24ClassCode('Söder'), isTrue);
      expect(isValidSkola24ClassCode('NyInd3-26'), isTrue);
    });

    test('rejects unsafe codes', () {
      expect(isValidSkola24ClassCode(''), isFalse);
      expect(isValidSkola24ClassCode('   '), isFalse);
      expect(isValidSkola24ClassCode('../T1cs'), isFalse);
      expect(isValidSkola24ClassCode('T1 cs'), isFalse);
      expect(isValidSkola24ClassCode('T1cs/\n'), isFalse);
      expect(isValidSkola24ClassCode('x' * 40), isFalse);
    });

    test('trims accepted codes', () {
      expect(canonicalSkola24ClassCode('  T1cs  '), 'T1cs');
      expect(canonicalSkola24ClassCode('../T1b'), isNull);
    });
  });

  group('lesson parsing', () {
    test('maps the real payload to lessons', () {
      final lessons = <Skola24Lesson>[];
      for (final value
          in (jsonDecode(_lessonInfoJson) as List).cast<Object?>()) {
        final lesson = Skola24Lesson.fromJson(
          value,
          weekStart: DateTime(2026, 11, 23),
        );
        if (lesson != null) lessons.add(lesson);
      }
      expect(lessons, hasLength(2));

      final first = lessons.first;
      expect(first.guidId, 'ZGQ1MGIxZDMtMDM2MS1mNTRiLWJiYjEtMGQzODM0ZTY4MjA0');
      expect(first.dayOfWeekNumber, 1);
      expect(first.trimmedTexts, ['JOKERTID', 'TB-studietorget']);
      expect(first.name, 'JOKERTID');
      expect(first.teacher, 'TB-studietorget');
      expect(first.location, isNull);
      expect(first.start, DateTime(2026, 11, 23, 8, 10));
      expect(first.end, DateTime(2026, 11, 23, 11, 30));
      expect(first.date, DateTime(2026, 11, 23));

      final second = lessons.last;
      expect(second.name, 'Svenska som andrasprk');
      expect(second.teacher, 'SUL');
      expect(second.location, 'T11');
      expect(second.start, DateTime(2026, 11, 23, 12, 30));
      expect(second.end, DateTime(2026, 11, 23, 15, 50));
    });

    test('places each weekday on the matching date of the week', () {
      final monday = DateTime(2026, 11, 23);
      for (var day = 1; day <= 5; day++) {
        final lesson = Skola24Lesson.fromJson(<String, Object?>{
          'guidId': 'g$day',
          'texts': <String>['Timme', 'Lärare', 'Rum'],
          'timeStart': '09:00:00',
          'timeEnd': '10:00:00',
          'dayOfWeekNumber': day,
        }, weekStart: monday);
        expect(lesson, isNotNull);
        expect(lesson!.date, DateTime(2026, 11, 23 + (day - 1)));
      }
    });

    test('ignores entries without an identity', () {
      expect(
        Skola24Lesson.fromJson(
          <String, Object?>{'texts': <String>['x']},
          weekStart: DateTime(2026, 11, 23),
        ),
        isNull,
      );
      expect(
        Skola24Lesson.fromJson(null, weekStart: DateTime(2026, 11, 23)),
        isNull,
      );
    });

    test('ignores entries with malformed times', () {
      expect(
        Skola24Lesson.fromJson(<String, Object?>{
          'guidId': 'g',
          'timeStart': 'not-a-time',
          'timeEnd': '10:00:00',
          'dayOfWeekNumber': 1,
        }, weekStart: DateTime(2026, 11, 23)),
        isNull,
      );
      expect(
        Skola24Lesson.fromJson(<String, Object?>{
          'guidId': 'g',
          'timeStart': '09:00:00',
          'timeEnd': '10:00:00',
          'dayOfWeekNumber': 9,
        }, weekStart: DateTime(2026, 11, 23)),
        isNull,
      );
    });
  });

  group('ISO weeks', () {
    test('finds the Monday of a week', () {
      expect(isoWeekStart(2026, 48), DateTime(2026, 11, 23));
      expect(isoWeekStart(2026, 49), DateTime(2026, 11, 30));
      expect(isoWeekStart(2027, 1), DateTime(2027, 1, 4));
      expect(isoWeekStart(2024, 1), DateTime(2024, 1, 1));
    });

    test('reports the week number and week-year', () {
      expect(isoWeekNumber(DateTime(2026, 11, 23)), 48);
      expect(isoWeekYear(DateTime(2026, 11, 23)), 2026);
      expect(isoWeekNumber(DateTime(2027, 1, 4)), 1);
      expect(isoWeekYear(DateTime(2027, 1, 4)), 2027);
      // A date in the last days of December can belong to the first week of
      // the next year.
      expect(isoWeekYear(DateTime(2026, 12, 31)), 2026);
    });
  });

  group('non-teaching days', () {
    Skola24Lesson build(List<String> texts, int minutes) => Skola24Lesson(
      guidId: 'g',
      texts: texts,
      start: DateTime(2026, 11, 23, 8),
      end: DateTime(2026, 11, 23, 8).add(Duration(minutes: minutes)),
      dayOfWeekNumber: 1,
    );

    test('recognizes the day markers used by the school', () {
      expect(isSkola24NonLesson(build(<String>['Ledig'], 510)), isTrue);
      expect(isSkola24NonLesson(build(<String>['Röd Dag'], 510)), isTrue);
      expect(isSkola24NonLesson(build(<String>['Studiedag'], 510)), isTrue);
    });

    test('recognizes a full day without teacher or room', () {
      expect(isSkola24NonLesson(build(<String>['Något annat'], 510)), isTrue);
    });

    test('keeps real lessons', () {
      expect(
        isSkola24NonLesson(build(<String>['Matematik', 'ElBe', 'T27'], 120)),
        isFalse,
      );
      expect(
        isSkola24NonLesson(build(<String>['Mentorstid', 'LiJo'], 40)),
        isFalse,
      );
    });
  });

  group('live API', () {
    late Skola24Client client;
    setUp(() => client = Skola24Client());
    tearDown(() => client.close());

    test('the documented flow returns a class schedule', () async {
      final scope = await client.fetchScope(_host, _school);
      expect(scope, isNotEmpty);

      final years = await client.fetchSchoolYears(scope, _host);
      expect(years, isNotEmpty);
      final year = years.first;
      expect(year.guid, _schoolYearGuid);

      final classes = await client.fetchClasses(scope, _host, _unitGuid);
      expect(classes.length, greaterThan(20));
      expect(
        classes.map((c) => c.groupName),
        contains('T1cs'),
      );

      final lessons = await client.fetchLessons(
        scope: scope,
        host: _host,
        unitGuid: _unitGuid,
        schoolYearGuid: year.guid,
        selectionType: Skola24SelectionType.classGuid,
        selection: _t1csGuid,
        week: 48,
        year: 2026,
      );
      expect(lessons.validationMessages, isEmpty);
      expect(lessons.lessons, isNotEmpty);
      expect(lessons.lessons.first.name, isNotEmpty);
      // Every lesson of the school carries the colour of its subject.
      expect(lessons.lessons.every((l) => l.color != null), isTrue);
      expect(lessons.lessons.first.color, matches(r"^#[0-9A-F]{6}$"));
      final distinct = lessons.lessons.map((l) => l.color).toSet();
      expect(distinct.length, greaterThan(1));
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('a personal ID renders its own schedule', () async {
      final scope = await client.fetchScope(_host, _school);
      final signature = await client.fetchPersonSignature(scope, 'Evoker');
      final years = await client.fetchSchoolYears(scope, _host);
      final result = await client.fetchLessons(
        scope: scope,
        host: _host,
        unitGuid: _unitGuid,
        schoolYearGuid: years.first.guid,
        selectionType: Skola24SelectionType.person,
        selection: signature,
        week: 48,
        year: 2026,
      );
      expect(result.validationMessages, isEmpty);
      expect(result.lessons, isNotEmpty);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('a date range covers every week of the range', () async {
      final scope = await client.fetchScope(_host, _school);
      final years = await client.fetchSchoolYears(scope, _host);
      final result = await client.fetchLessonsInRange(
        scope: scope,
        host: _host,
        unitGuid: _unitGuid,
        schoolYearGuid: years.first.guid,
        selectionType: Skola24SelectionType.classGuid,
        selection: _t1csGuid,
        from: DateTime(2026, 11, 23),
        to: DateTime(2026, 11, 29),
      );
      expect(result.validationMessages, isEmpty);
      expect(result.lessons, isNotEmpty);
      expect(
        result.lessons.every((lesson) => lesson.start.weekday <= DateTime.friday),
        isTrue,
      );
      expect(
        result.lessons.every(
          (lesson) =>
              !lesson.start.isBefore(DateTime(2026, 11, 23)) &&
              !lesson.start.isAfter(DateTime(2026, 11, 29, 23, 59)),
        ),
        isTrue,
      );
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('an unknown personal ID is reported', () async {
      final scope = await client.fetchScope(_host, _school);
      final signature = await client.fetchPersonSignature(
        scope,
        'NOT-A-REAL-ID-12345',
      );
      final years = await client.fetchSchoolYears(scope, _host);
      final result = await client.fetchLessons(
        scope: scope,
        host: _host,
        unitGuid: _unitGuid,
        schoolYearGuid: years.first.guid,
        selectionType: Skola24SelectionType.person,
        selection: signature,
        week: 48,
        year: 2026,
      );
      expect(result.lessons, isEmpty);
      expect(result.validationMessages, isNotEmpty);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('lesson colours', () {
    /// Real `boxList` payload captured from the live site on 2026-11-26.
    const boxListJson = '''
    [
      {"x":0,"y":687,"width":999,"height":112,"bColor":"#FFFFFF","fColor":"#FFFFFF","id":0,"parentId":null,"type":"Footer","lessonGuids":null},
      {"x":0,"y":0,"width":999,"height":81,"bColor":"#FFFFFF","fColor":"#000000","id":40,"parentId":null,"type":"HeadingDay","lessonGuids":null},
      {"x":50,"y":50,"width":100,"height":80,"bColor":"#A875DB","fColor":"#000000","id":50,"parentId":null,"type":"Lesson","lessonGuids":["YmEzZDQ2MWQtNTliMi1mZjlhLTlkZDgtMWRjMzViYWUwNDgy"]},
      {"x":60,"y":50,"width":100,"height":80,"bColor":"#0000ff","fColor":"#000000","id":51,"parentId":null,"type":"Lesson","lessonGuids":["OGNiM2M1MDMtZjhhNC1mNDYxLTkyZWUtYWE5YzkwMmE4NDYx"]},
      {"x":70,"y":50,"width":100,"height":80,"bColor":"not-a-colour","fColor":"#000000","id":52,"parentId":null,"type":"Lesson","lessonGuids":["ZGQ1MGIxZDMtMDM2MS1mNTRiLWJiYjEtMGQzODM0ZTY4MjA0"]}
    ]
    ''';

    test('reads the colour of every lesson box', () {
      final colors = Skola24RenderColors.fromJson(jsonDecode(boxListJson));
      expect(colors.isEmpty, isFalse);
      expect(colors['YmEzZDQ2MWQtNTliMi1mZjlhLTlkZDgtMWRjMzViYWUwNDgy'], '#A875DB');
      // A lower-case hex colour is normalized to upper case.
      expect(colors['OGNiM2M1MDMtZjhhNC1mNDYxLTkyZWUtYWE5YzkwMmE4NDYx'], '#0000FF');
      // A malformed colour is dropped rather than guessed at.
      expect(colors['ZGQ1MGIxZDMtMDM2MS1mNTRiLWJiYjEtMGQzODM0ZTY4MjA0'], isNull);
    });

    test('ignores boxes that are not lesson boxes', () {
      final colors = Skola24RenderColors.fromJson(<Object?>[
        <String, Object?>{
          'type': 'HeadingDay',
          'bColor': '#FF0000',
          'lessonGuids': <String>['g'],
        },
      ]);
      expect(colors.isEmpty, isTrue);
      expect(colors['g'], isNull);
    });

    test('returns an empty map for an unusable payload', () {
      expect(Skola24RenderColors.fromJson(null).isEmpty, isTrue);
      expect(Skola24RenderColors.fromJson('nope').isEmpty, isTrue);
      expect(Skola24RenderColors.fromJson(<Object?>[1]).isEmpty, isTrue);
    });

    test('maps a colour onto a lesson through its guid', () {
      final colors = Skola24RenderColors.fromJson(jsonDecode(boxListJson));
      final lesson = Skola24Lesson.fromJson(
        <String, Object?>{
          'guidId': 'YmEzZDQ2MWQtNTliMi1mZjlhLTlkZDgtMWRjMzViYWUwNDgy',
          'texts': <String>['Fysik 2', 'AN', 'T25'],
          'timeStart': '09:00:00',
          'timeEnd': '10:00:00',
          'dayOfWeekNumber': 1,
        },
        weekStart: DateTime(2026, 11, 23),
        colors: colors.byGuid,
      );
      expect(lesson, isNotNull);
      expect(lesson!.color, '#A875DB');
    });

    test('a lesson without a colour carries none', () {
      final lesson = Skola24Lesson.fromJson(
        <String, Object?>{
          'guidId': 'unknown-guid',
          'texts': <String>['Fysik 2'],
          'timeStart': '09:00:00',
          'timeEnd': '10:00:00',
          'dayOfWeekNumber': 1,
        },
        weekStart: DateTime(2026, 11, 23),
        colors: const <String, String>{},
      );
      expect(lesson!.color, isNull);
    });

    test('normalizes upstream colors', () {
      expect(normalizeSkola24Color('#A875DB'), '#A875DB');
      expect(normalizeSkola24Color('#a875db'), '#A875DB');
      expect(normalizeSkola24Color('  #a875db  '), '#A875DB');
      expect(normalizeSkola24Color('#A875D'), isNull);
      expect(normalizeSkola24Color('A875DB'), isNull);
      expect(normalizeSkola24Color('rgb(1,2,3)'), isNull);
      expect(normalizeSkola24Color(null), isNull);
      expect(normalizeSkola24Color(0), isNull);
    });
  });
}
