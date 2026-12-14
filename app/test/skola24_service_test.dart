import 'dart:async';
import 'dart:convert';

import 'package:flow/api/storage/skola24/constants.dart';
import 'package:flow/api/storage/skola24/selection.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_skola24/flow_skola24.dart' as skola24;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _openTestDatabase({
  String name = '',
  int? version,
  FutureOr<void> Function(Database, int, int)? onUpgrade,
  FutureOr<void> Function(Database, int)? onCreate,
}) => databaseFactoryFfi.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(
    version: version,
    onUpgrade: onUpgrade,
    onCreate: onCreate,
    singleInstance: false,
  ),
);

void main() {
  setupAPI();
  sqfliteFfiInit();

  late DatabaseService database;
  late _FakeSkola24 upstream;
  late Skola24Service service;
  late DateTime now;

  setUp(() async {
    database = DatabaseService(_openTestDatabase);
    await database.setup('test');
    await database.db.execute('PRAGMA foreign_keys = ON');
    upstream = _FakeSkola24();
    now = DateTime(2026, 11, 25, 12);
    service = Skola24Service(database, client: upstream, now: () => now);
  });

  tearDown(() => database.db.close());

  test('fetches classes and stores lessons as fixed calendar items', () async {
    upstream.classes = <skola24.Skola24Class>[
      const skola24.Skola24Class(groupGuid: 'guid-t1cs', groupName: 'T1cs'),
    ];
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

    expect(await service.fetchClasses(), hasLength(1));
    final state = await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    expect(state.activeScope, 'T1cs');
    expect(state.lastAttempt, now.millisecondsSinceEpoch);
    expect(state.lastSuccess, now.millisecondsSinceEpoch);
    expect(state.retryCount, 0);
    expect(state.nextRetry, isNull);
    expect(state.lastError, isNull);

    final rows = await _calendarItems(database);
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row['runtimeType'], 'FixedCalendarItem');
    expect(row['name'], 'Programmering 1');
    expect(row['description'], 'SJK\nT13');
    expect(row['location'], 'T13');
    expect(row['eventId'], isNull);
    expect(row['status'], 'confirmed');
    expect(
      row['start'],
      DateTime(2026, 11, 23, 8, 10).millisecondsSinceEpoch ~/ 1000,
    );
    expect(
      row['end'],
      DateTime(2026, 11, 23, 11, 30).millisecondsSinceEpoch ~/ 1000,
    );

    final provenance = await database.db.query('calendarItemSources');
    expect(provenance, hasLength(1));
    expect(provenance.single['source'], skola24SourceKey);
    expect(provenance.single['scope'], 'T1cs');
    final snapshot = jsonDecode(
      provenance.single['snapshot']! as String,
    ) as Map<String, dynamic>;
    expect(snapshot['version'], Skola24Service.snapshotVersion);
    expect(snapshot['lessonGuid'], 'lesson-1');
    expect(snapshot['date'], '2026-11-23');
    expect(snapshot['startTime'], '08:10');
    expect(snapshot['endTime'], '11:30');
  });

  test('a personal ID is imported under its own scope', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

    final state = await service.synchronize(
      selection: const Skola24Selection.person(scope: 'Söder'),
    );

    expect(state.activeScope, 'Söder');
    final provenance = await _provenanceRows(database);
    expect(provenance.single['scope'], 'Söder');
    expect(upstream.lastSelectionType, skola24.Skola24SelectionType.person);
    expect(upstream.lastPersonId, 'Söder');
  });

  test('Unicode class names are preserved end to end', () async {
    upstream.classes = <skola24.Skola24Class>[
      const skola24.Skola24Class(groupGuid: 'guid', groupName: 'Söder'),
    ];
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

    final state = await service.synchronize(
      selection: Skola24Selection.class_(classGuid: 'guid', className: 'Söder'),
    );

    expect(state.activeScope, 'Söder');
    final provenance = await _provenanceRows(database);
    expect(provenance.single['scope'], 'Söder');
  });

  test('non-teaching days are not imported', () async {
    upstream.lessons = <skola24.Skola24Lesson>[
      _lesson(),
      _lesson(
        guidId: 'holiday',
        texts: <String>['Ledig', '', ''],
        start: DateTime(2026, 11, 25, 8),
        end: DateTime(2026, 11, 25, 16, 30),
      ),
    ];

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    final rows = await _calendarItems(database);
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Programmering 1');
  });

  test('an upstream validation message fails the import', () async {
    upstream.validationMessages = <String>['Felaktigt ID'];

    await expectLater(
      service.synchronize(
        selection: const Skola24Selection.person(scope: 'NOPE'),
      ),
      throwsA(isA<skola24.Skola24Exception>()),
    );

    final state = await service.getState();
    expect(state.lastSuccess, isNull);
    expect(state.retryCount, 1);
    expect(state.nextRetry, isNotNull);
    expect(state.lastError, contains('Felaktigt ID'));
  });

  test('a network failure preserves the previous schedule', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );
    final original = await _calendarItems(database);
    expect(original, hasLength(1));

    upstream.error = const skola24.Skola24Exception('Network down');
    await expectLater(
      service.synchronize(
        selection: Skola24Selection.class_(
          classGuid: 'guid-t1cs',
          className: 'T1cs',
        ),
      ),
      throwsA(isA<skola24.Skola24Exception>()),
    );

    final current = await _calendarItems(database);
    expect(current, hasLength(1));
    expect(current.single['name'], 'Programmering 1');

    final state = await service.getState();
    expect(state.lastSuccess, now.millisecondsSinceEpoch);
    expect(state.retryCount, 1);
    expect(state.lastError, 'Network down');
  });

  test('a changed selection replaces the previous entries', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    await service.synchronize(
      selection: const Skola24Selection.person(scope: 'Evoker'),
    );

    final rows = await _calendarItems(database);
    expect(rows, hasLength(1));
    final provenance = await _provenanceRows(database);
    expect(provenance.single['scope'], 'Evoker');
  });

  test('a local edit survives an unchanged upstream value', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    await _updateCalendarItem(database, name: 'My own name');

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    final rows = await _calendarItems(database);
    expect(rows.single['name'], 'My own name');
  });

  test('an upstream change overwrites the local edit', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    await _updateCalendarItem(database, name: 'My own name');

    upstream.lessons = <skola24.Skola24Lesson>[
      _lesson(texts: <String>['Programmering 2', 'SJK', 'T13']),
    ];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    final rows = await _calendarItems(database);
    expect(rows.single['name'], 'Programmering 2');
  });

  test('an entry that disappears upstream is removed', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    upstream.lessons = <skola24.Skola24Lesson>[];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    expect(await _calendarItems(database), isEmpty);
    expect(await _provenanceRows(database), isEmpty);
  });

  test('the due check follows the interval and the retry backoff', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

    expect(await service.isDue(scope: 'T1cs', intervalMinutes: 1440), isTrue);

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    expect(await service.isDue(scope: 'T1cs', intervalMinutes: 1440), isFalse);
    expect(await service.isDue(scope: 'T1cs', intervalMinutes: 60), isFalse);

    // A different selection is always due.
    expect(await service.isDue(scope: 'Evoker', intervalMinutes: 1440), isTrue);
  });

  test('the retry backoff grows with the number of failures', () {
    expect(
      service.calculateNextRetry(0, from: DateTime(2026, 1, 1)),
      DateTime(2026, 1, 1, 0, 1),
    );
    expect(
      service.calculateNextRetry(1, from: DateTime(2026, 1, 1)),
      DateTime(2026, 1, 1, 0, 5),
    );
    expect(
      service.calculateNextRetry(2, from: DateTime(2026, 1, 1)),
      DateTime(2026, 1, 1, 0, 15),
    );
    expect(
      service.calculateNextRetry(9, from: DateTime(2026, 1, 1)),
      DateTime(2026, 1, 1, 1),
    );
  });

  test('an empty scope is rejected before a request is made', () {
    expect(
      () => service.synchronize(
        selection: const Skola24Selection.person(scope: '  '),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('clear removes the imported entries and the scheduler state', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    await service.clear();

    expect(await _calendarItems(database), isEmpty);
    expect(await _provenanceRows(database), isEmpty);
    expect((await service.getState()).activeScope, isNull);
  });

  test(
    'a client that holds the school configuration imports without it',
    () async {
      // A proxy client resolves the scope, the unit, and the school year
      // itself, so the service must not require them.
      final proxy = _FakeSkola24(resolvesSchoolConfiguration: true);
      final proxyService = Skola24Service(database, client: proxy);
      proxy.lessons = <skola24.Skola24Lesson>[_lesson()];

      final state = await proxyService.synchronize(
        selection: Skola24Selection.class_(
          classGuid: 'guid-t1cs',
          className: 'T1cs',
        ),
      );

      expect(state.activeScope, 'T1cs');
      expect(await _calendarItems(database), hasLength(1));
    },
  );

  test(
    'imported lessons are categorised and carry the upstream colour',
    () async {
      // Skola24 paints every subject in its own colour, and the timetable
      // lists lessons, so the import tags both.
      upstream.lessons = <skola24.Skola24Lesson>[
        _lesson(guidId: 'l1', color: '#A875DB'),
        _lesson(guidId: 'l2', color: '#0000FF'),
      ];

      await service.synchronize(
        selection: Skola24Selection.class_(
          classGuid: 'guid-t1cs',
          className: 'T1cs',
        ),
      );

      final rows = await _calendarItems(database);
      expect(rows, hasLength(2));
      expect(
        rows.map((row) => row['category']),
        everyElement(CalendarItemCategory.lesson.name),
      );
      expect(rows.map((row) => row['color']).toSet(), {'#A875DB', '#0000FF'});
    },
  );

  test('a lesson without a colour is stored without one', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    final rows = await _calendarItems(database);
    expect(rows.single['color'], isNull);
  });

  test('a locally chosen colour survives a re-import', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson(color: '#A875DB')];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    // The user picks a different colour for the lesson.
    await database.db.update('calendarItems', <String, Object?>{
      'color': '#E91E63',
    });

    // The upstream colour did not change, so the local colour is kept.
    upstream.lessons = <skola24.Skola24Lesson>[_lesson(color: '#A875DB')];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    expect((await _calendarItems(database)).single['color'], '#E91E63');
  });

  test('an upstream colour change replaces the local colour', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson(color: '#A875DB')];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );
    await database.db.update('calendarItems', <String, Object?>{
      'color': '#E91E63',
    });

    // The school changed the colour of the subject upstream, so the local
    // colour is overwritten.
    upstream.lessons = <skola24.Skola24Lesson>[_lesson(color: '#3F51B5')];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );

    expect((await _calendarItems(database)).single['color'], '#3F51B5');
  });

  test(
    'fetchSchedule returns the timetable without writing to the calendar',
    () async {
      upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

      final lessons = await service.fetchSchedule(
        selection: Skola24Selection.class_(
          classGuid: 'guid-t1cs',
          className: 'T1cs',
        ),
      );

      // The schedule tab reads the timetable directly, so the lessons are
      // available without anything being installed as a calendar item.
      expect(lessons, hasLength(1));
      expect(lessons.single.name, 'Programmering 1');
      expect(lessons.single.upstreamId, isNotEmpty);
      expect(await _calendarItems(database), isEmpty);
    },
  );

  test(
    'a synchronization without persisting leaves the calendar untouched',
    () async {
      upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

      final state = await service.synchronize(
        selection: Skola24Selection.class_(
          classGuid: 'guid-t1cs',
          className: 'T1cs',
        ),
        persist: false,
      );

      // The schedule is still fetched, so the state reports success, but no
      // lesson reaches the local calendar.
      expect(state.activeScope, 'T1cs');
      expect(state.lastSuccess, isNotNull);
      expect(await _calendarItems(database), isEmpty);
      // The fetched timetable is exposed so the tab and the reminders can read
      // it without asking the API again.
      expect(service.lastSchedule, hasLength(1));
      expect(service.lastSchedule.single.name, 'Programmering 1');
    },
  );

  test('an existing import is removed when persisting is turned off', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );
    expect(await _calendarItems(database), hasLength(1));

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
      persist: false,
    );

    // Otherwise the lessons would stay in the calendar after the user turned
    // the import off.
    expect(await _calendarItems(database), isEmpty);
    expect(await _provenanceRows(database), isEmpty);
  });

  test('an excluded lesson is not written to the calendar', () async {
    upstream.lessons = <skola24.Skola24Lesson>[
      _lesson(guidId: 'lesson-1'),
      _lesson(
        guidId: 'lesson-2',
        texts: const <String>['Programmering 2', 'SJK', 'T13'],
      ),
    ];

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );
    expect(await _calendarItems(database), hasLength(2));

    // Only the excluded lesson is dropped from the calendar; the other is
    // still imported.
    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
      excludedLessonGuids: const <String>{'lesson-1'},
    );

    final rows = await _calendarItems(database);
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Programmering 2');
    // And the provenance row for it went with it.
    final provenance = await _provenanceRows(database);
    expect(provenance, hasLength(1));
    expect(provenance.single['upstreamId'], 'lesson-2@2026-11-23');

    // The timetable itself still carries both lessons, so showing the excluded
    // one again works without waiting for the next fetch.
    expect(service.lastSchedule, hasLength(2));
  });

  test('a lesson excluded on a later sync is removed from the calendar', () async {
    upstream.lessons = <skola24.Skola24Lesson>[_lesson()];

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
    );
    expect(await _calendarItems(database), hasLength(1));

    await service.synchronize(
      selection: Skola24Selection.class_(
        classGuid: 'guid-t1cs',
        className: 'T1cs',
      ),
      excludedLessonGuids: const <String>{'lesson-1'},
    );

    // Otherwise the lesson the user stopped following stays in their calendar.
    expect(await _calendarItems(database), isEmpty);
    expect(await _provenanceRows(database), isEmpty);
  });
}

final class _FakeSkola24 implements skola24.Skola24ScheduleClient {
  _FakeSkola24({this.resolvesSchoolConfiguration = false});

  @override
  final bool resolvesSchoolConfiguration;

  List<skola24.Skola24Class> classes = const [];
  List<skola24.Skola24Lesson> lessons = const [];
  List<String> validationMessages = const [];
  Object? error;
  skola24.Skola24SelectionType? lastSelectionType;
  String? lastPersonId;

  @override
  Future<String> fetchScope(String host, String schoolName) async => 'scope';

  @override
  Future<List<skola24.Skola24School>> fetchUnits(
    String scope,
    String host,
  ) async {
    if (resolvesSchoolConfiguration) return const [];
    return const [
      skola24.Skola24School(
        unitGuid: 'unit-guid',
        unitId: 'Göteborgs Tekniska College',
      ),
    ];
  }

  @override
  Future<List<skola24.Skola24SchoolYear>> fetchSchoolYears(
    String scope,
    String host,
  ) async {
    if (resolvesSchoolConfiguration) return const [];
    return const [
      skola24.Skola24SchoolYear(
        guid: 'year-guid',
        name: 'Innevarande',
        from: null,
        to: null,
      ),
    ];
  }

  @override
  Future<List<skola24.Skola24Class>> fetchClasses(
    String scope,
    String host,
    String unitGuid,
  ) async {
    final currentError = error;
    if (currentError != null) throw currentError;
    return classes;
  }

  @override
  Future<String> fetchPersonSignature(String scope, String id) async {
    lastPersonId = id;
    final currentError = error;
    if (currentError != null) throw currentError;
    return 'signature';
  }

  @override
  Future<skola24.Skola24RenderResult> fetchLessonsInRange({
    required String scope,
    required String host,
    required String unitGuid,
    required String schoolYearGuid,
    required skola24.Skola24SelectionType selectionType,
    required String selection,
    required DateTime from,
    required DateTime to,
  }) async {
    lastSelectionType = selectionType;
    final currentError = error;
    if (currentError != null) throw currentError;
    return skola24.Skola24RenderResult(
      lessons: lessons,
      validationMessages: validationMessages,
    );
  }
}

skola24.Skola24Lesson _lesson({
  String guidId = 'lesson-1',
  List<String> texts = const <String>['Programmering 1', 'SJK', 'T13'],
  DateTime? start,
  DateTime? end,
  String? color,
}) => skola24.Skola24Lesson(
  guidId: guidId,
  texts: texts,
  start: start ?? DateTime(2026, 11, 23, 8, 10),
  end: end ?? DateTime(2026, 11, 23, 11, 30),
  dayOfWeekNumber: 1,
  color: color,
);

Future<List<Map<String, Object?>>> _calendarItems(
  DatabaseService database,
) async => database.db.query('calendarItems', orderBy: 'start ASC, name ASC');

Future<List<Map<String, Object?>>> _provenanceRows(
  DatabaseService database,
) async => database.db.query('calendarItemSources', orderBy: 'upstreamId ASC');

Future<void> _updateCalendarItem(
  DatabaseService database, {
  required String name,
}) async {
  final rows = await _calendarItems(database);
  await database.db.update(
    'calendarItems',
    <String, Object?>{'name': name},
    where: 'id = ?',
    whereArgs: <Object?>[rows.single['id']],
  );
}
