import 'package:flow_gtc/flow_gtc.dart';
import 'package:test/test.dart';

void main() {
  group('GtcActivityType', () {
    test('parses all known Swedish labels case-insensitively', () {
      expect(GtcActivityType.fromLabel('Prov'), GtcActivityType.exam);
      expect(
        GtcActivityType.fromLabel('inlämning'),
        GtcActivityType.submission,
      );
      expect(
        GtcActivityType.fromLabel('Presentation'),
        GtcActivityType.presentation,
      );
      expect(
        GtcActivityType.fromLabel('Uppsatsskrivning'),
        GtcActivityType.thesis,
      );
    });

    test('retains an unknown label', () {
      final type = GtcActivityType.fromLabel('Laboration');

      expect(type.name, 'unknown');
      expect(type.label, 'Laboration');
      expect(type.isKnown, isFalse);
      expect(type, isNot(GtcActivityType.unknown));
    });

    test('uses the canonical unknown value for an empty label', () {
      expect(GtcActivityType.fromLabel('  '), GtcActivityType.unknown);
      expect(GtcActivityType.unknownLabel(''), GtcActivityType.unknown);
    });

    test('finds known types by machine-readable name', () {
      expect(GtcActivityType.tryFromName('exam'), GtcActivityType.exam);
      expect(GtcActivityType.tryFromName('THESIS'), GtcActivityType.thesis);
      expect(GtcActivityType.tryFromName('not-a-type'), isNull);
    });

    test('maps the legacy colored heading classes', () {
      expect(
        GtcActivityType.fromHtmlClasses('normalröd'),
        GtcActivityType.exam,
      );
      expect(
        GtcActivityType.fromHtmlClasses('normalgrön'),
        GtcActivityType.submission,
      );
      expect(
        GtcActivityType.fromHtmlClasses('normalblå'),
        GtcActivityType.presentation,
      );
      expect(
        GtcActivityType.fromHtmlClasses('unrelated'),
        GtcActivityType.unknown,
      );
    });
  });

  group('GtcClass', () {
    test('round-trips through the proxy JSON representation', () {
      const original = GtcClass(code: 'In1', displayName: 'In1>');

      expect(original.toJson(), <String, Object?>{
        'code': 'In1',
        'displayName': 'In1>',
      });
      expect(GtcClass.fromJson(original.toJson()), original);
    });

    test('rejects invalid JSON', () {
      expect(
        () => GtcClass.fromJson(<String, dynamic>{
          'code': '',
          'displayName': 'x',
        }),
        throwsFormatException,
      );
      expect(
        () => GtcClass.fromJson(<String, dynamic>{'code': 'In1'}),
        throwsFormatException,
      );
      expect(
        () => GtcClass.fromJson(<String, dynamic>{
          'code': '../T1b',
          'displayName': 'Invalid',
        }),
        throwsFormatException,
      );
    });
  });

  group('GtcActivity', () {
    test('uses the proxy representation for an activity', () {
      final activity = GtcActivity(
        id: 'registered:2026-09-07T16:54:17|0',
        title: 'Elektriska kretsar',
        type: GtcActivityType.exam,
        combinedTypes: <GtcActivityType>[GtcActivityType.presentation],
        teacher: 'Lena Hammersberg',
        registrationTimestamp: null,
      );

      expect(activity.toJson(), <String, Object?>{
        'id': 'registered:2026-09-07T16:54:17|0',
        'title': 'Elektriska kretsar',
        'type': 'exam',
        'typeLabel': 'Prov',
        'teacher': 'Lena Hammersberg',
        'registrationTimestamp': null,
        'categories': <String>['Prov', 'Presentation'],
        'combinedTypes': <String>['Presentation'],
      });
    });

    test('exposes combined types as an immutable snapshot', () {
      final source = <GtcActivityType>[GtcActivityType.presentation];
      final activity = GtcActivity(
        id: 'activity-1',
        title: 'Prov',
        type: GtcActivityType.exam,
        combinedTypes: source,
      );
      source.add(GtcActivityType.submission);

      expect(activity.combinedTypes, <GtcActivityType>[
        GtcActivityType.presentation,
      ]);
      expect(
        () => activity.combinedTypes.add(GtcActivityType.submission),
        throwsUnsupportedError,
      );
    });

    test('round-trips a complete activity', () {
      final original = GtcActivity(
        id: 'registered:2026-08-18T10:58:37|0',
        title: 'Music and Lyrics – analys',
        type: GtcActivityType.submission,
        combinedTypes: const <GtcActivityType>[GtcActivityType.presentation],
        teacher: 'Susanne Larsson',
        registrationTimestamp: DateTime(2026, 8, 18, 10, 58, 37),
      );

      final decoded = GtcActivity.fromJson(original.toJson());

      expect(decoded, original);
      expect(decoded.combinedTypes, <GtcActivityType>[
        GtcActivityType.presentation,
      ]);
      expect(decoded.types, hasLength(2));
    });

    test('deserializes the current proxy categories representation', () {
      final activity = GtcActivity.fromJson(<String, dynamic>{
        'id': 'activity-1',
        'title': 'Okänd aktivitet',
        'type': 'unknown',
        'typeLabel': 'Laboration',
        'teacher': null,
        'registrationTimestamp': null,
        'categories': <String>['Laboration'],
        'combinedTypes': <String>[],
      });

      expect(activity.type.label, 'Laboration');
      expect(activity.type.isKnown, isFalse);
      expect(activity.types, hasLength(1));
    });

    test('accepts machine-readable names in combinedTypes', () {
      final activity = GtcActivity.fromJson(<String, dynamic>{
        'id': 'activity-2',
        'title': 'Prov',
        'type': 'exam',
        'typeLabel': 'Prov',
        'teacher': null,
        'registrationTimestamp': null,
        'combinedTypes': <String>['thesis'],
      });

      expect(activity.type, GtcActivityType.exam);
      expect(activity.combinedTypes, <GtcActivityType>[GtcActivityType.thesis]);
    });

    test('rejects malformed JSON values', () {
      expect(
        () => GtcActivity.fromJson(<String, dynamic>{'id': '', 'title': 'x'}),
        throwsFormatException,
      );
      expect(
        () => GtcActivity.fromJson(<String, dynamic>{
          'id': 'id',
          'title': 'x',
          'categories': 'Prov',
        }),
        throwsFormatException,
      );
      expect(
        () => GtcActivity.fromJson(<String, dynamic>{
          'id': 'id',
          'title': 'x',
          'registrationTimestamp': 'not-a-date',
        }),
        throwsFormatException,
      );
      expect(
        () => GtcActivity.fromJson(<String, dynamic>{
          'id': 'id',
          'title': 'x',
          'registrationTimestamp': '2026-02-30T10:15:00',
        }),
        throwsFormatException,
      );
    });
  });

  group('GtcScheduleItem', () {
    test('round-trips through JSON', () {
      final original = GtcScheduleItem(
        date: DateTime.utc(2026, 9, 1),
        activity: GtcActivity(
          id: 'registered:2026-08-18T10:58:37|0',
          title: 'Music and Lyrics',
          type: GtcActivityType.submission,
        ),
      );

      final decoded = GtcScheduleItem.fromJson(original.toJson());

      expect(decoded, original);
    });

    test('keeps its upstream identity when an activity moves', () {
      final activity = GtcActivity(
        id: 'registered:2026-08-18T10:58:37|0',
        title: 'Prov',
        type: GtcActivityType.exam,
      );
      final original = GtcScheduleItem(
        date: DateTime(2026, 9, 1),
        activity: activity,
      );
      final moved = GtcScheduleItem(
        date: DateTime(2026, 9, 8),
        activity: activity,
      );

      expect(original.date, isNot(moved.date));
      expect(original.upstreamId, activity.id);
      expect(moved.upstreamId, activity.id);
      expect(original.upstreamId, moved.upstreamId);
    });
  });

  group('GtcSchedule', () {
    test('supports classCode and class-object construction', () {
      final fromCode = GtcSchedule(
        classCode: 'T1a',
        items: const <GtcScheduleItem>[],
      );
      final fromClass = GtcSchedule(
        clazz: const GtcClass(code: 'In1', displayName: 'In1>'),
        items: const <GtcScheduleItem>[],
      );

      expect(fromCode.classCode, 'T1a');
      expect(fromCode.clazz.code, 'T1a');
      expect(fromClass.classCode, 'In1');
      expect(fromClass.upstreamId, 'schedule:In1');
    });

    test('keeps the compact proxy representation for valid schedules', () {
      final schedule = GtcSchedule(
        clazz: const GtcClass(code: 'In1', displayName: 'In1>'),
        items: <GtcScheduleItem>[
          GtcScheduleItem(
            date: DateTime.utc(2026, 9, 1),
            activity: GtcActivity(
              id: 'registered:2026-08-18T10:58:37|0',
              title: 'Music and Lyrics',
              type: GtcActivityType.submission,
            ),
          ),
        ],
      );

      expect(schedule.toJson(), <String, Object?>{
        'classCode': 'In1',
        'items': <Map<String, Object?>>[
          <String, Object?>{
            'date': '2026-09-01T00:00:00.000Z',
            'activity': <String, Object?>{
              'id': 'registered:2026-08-18T10:58:37|0',
              'title': 'Music and Lyrics',
              'type': 'submission',
              'typeLabel': 'Inlämning',
              'teacher': null,
              'registrationTimestamp': null,
              'categories': <String>['Inlämning'],
              'combinedTypes': <String>[],
            },
          },
        ],
      });
    });

    test('round-trips schedule items', () {
      final original = GtcSchedule(
        clazz: const GtcClass(code: 'In1', displayName: 'In1>'),
        items: <GtcScheduleItem>[
          GtcScheduleItem(
            date: DateTime(2026, 9, 1),
            activity: GtcActivity(
              id: 'registered:2026-08-18T10:58:37|0',
              title: 'Music and Lyrics – analys',
              type: GtcActivityType.submission,
              combinedTypes: const <GtcActivityType>[
                GtcActivityType.presentation,
              ],
              teacher: 'Susanne Larsson',
              registrationTimestamp: DateTime(2026, 8, 18, 10, 58, 37),
            ),
          ),
        ],
      );

      final decoded = GtcSchedule.fromJson(original.toJson());

      expect(decoded.classCode, 'In1');
      expect(decoded.items, hasLength(1));
      expect(decoded.items.single.date, DateTime(2026, 9, 1));
      expect(decoded.items.single.activity.title, 'Music and Lyrics – analys');
      expect(decoded.items.single.activity.combinedTypes, <GtcActivityType>[
        GtcActivityType.presentation,
      ]);
      expect(
        decoded.items.single.activity.registrationTimestamp,
        DateTime(2026, 8, 18, 10, 58, 37),
      );
    });

    test('rejects an invalid schedule class code', () {
      expect(
        () => GtcSchedule.fromJson(<String, dynamic>{
          'classCode': '../T1b',
          'items': <Object?>[],
        }),
        throwsFormatException,
      );
    });

    test('round-trips invalid schedule state', () {
      final original = GtcSchedule(
        classCode: 'In1',
        items: const <GtcScheduleItem>[],
        isValid: false,
        validationError: 'Truncated row.',
      );

      final decoded = GtcSchedule.fromJson(original.toJson());

      expect(decoded.isValid, isFalse);
      expect(decoded.validationError, 'Truncated row.');
    });

    test('exposes an immutable item list', () {
      final schedule = GtcSchedule(
        classCode: 'In1',
        items: <GtcScheduleItem>[],
      );

      expect(
        () => schedule.items.add(
          GtcScheduleItem(
            date: DateTime(2026, 9, 1),
            activity: GtcActivity(id: 'id', title: 'Prov'),
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });
}
