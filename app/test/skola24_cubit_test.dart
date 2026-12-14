import 'dart:async';

import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_skola24/flow_skola24.dart' as skola24;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  late SettingsCubit settingsCubit;
  late _FakeSkola24Client client;
  late Skola24Cubit cubit;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    database = DatabaseService(_openTestDatabase);
    await database.setup('test');
    settingsCubit = SettingsCubit(await SharedPreferences.getInstance());
    client = _FakeSkola24Client();
    cubit = Skola24Cubit(
      settingsCubit,
      Skola24Service(database, client: client),
    );
  });

  tearDown(() async {
    await cubit.close();
    await settingsCubit.close();
    await database.db.close();
  });

  test('class choices are sorted and can be selected', () async {
    client.classes = const <skola24.Skola24Class>[
      skola24.Skola24Class(groupGuid: 'guid-t1b', groupName: 'T1b'),
      skola24.Skola24Class(groupGuid: 'guid-s', groupName: 'Söder'),
      skola24.Skola24Class(groupGuid: 'guid-a', groupName: 'A1'),
    ];

    await cubit.loadClasses();

    expect(cubit.state.classes.map((item) => item.groupName), <String>[
      'A1',
      'Söder',
      'T1b',
    ]);
    expect(await cubit.setEnabled(true), isFalse);

    await cubit.setClass('Söder');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.classCode, 'Söder');
    expect(cubit.state.currentScope, 'Söder');
  });

  test('invalid class codes cannot be selected', () async {
    await expectLater(cubit.setClass('../T1b'), throwsA(isA<ArgumentError>()));
    expect(cubit.state.classCode, isEmpty);
  });

  test('a personal ID overrides the class selection', () async {
    client.classes = const <skola24.Skola24Class>[
      skola24.Skola24Class(groupGuid: 'guid-t1cs', groupName: 'T1cs'),
    ];
    await cubit.loadClasses();
    await cubit.setClass('T1cs');

    await cubit.setPersonId('Evoker');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.currentScope, 'Evoker');

    await cubit.clearPersonId();
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.currentScope, 'T1cs');
  });

  test('an empty personal ID cannot be selected', () async {
    await expectLater(cubit.setPersonId('   '), throwsA(isA<ArgumentError>()));
    expect(cubit.state.personId, isEmpty);
  });

  test('enabling requires a class or a personal ID', () async {
    expect(await cubit.setEnabled(true), isFalse);
    expect(cubit.state.enabled, isFalse);

    await cubit.setPersonId('T1cs');
    await Future<void>.delayed(Duration.zero);

    expect(await cubit.setEnabled(true), isTrue);
    expect(cubit.state.enabled, isTrue);
  });

  test('a manual sync imports the selected class timetable', () async {
    client.classes = const <skola24.Skola24Class>[
      skola24.Skola24Class(groupGuid: 'guid-t1cs', groupName: 'T1cs'),
    ];
    client.lessons = <skola24.Skola24Lesson>[_lesson()];

    await cubit.loadClasses();
    await cubit.setClass('T1cs');
    await cubit.syncNow();

    expect(cubit.state.syncing, isFalse);
    expect(cubit.state.syncError, isNull);
    expect(cubit.state.syncState?.activeScope, 'T1cs');
    expect(client.lastSelectionType, skola24.Skola24SelectionType.classGuid);
    expect(client.lastSelection, 'guid-t1cs');

    final rows = await database.db.query('calendarItems');
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Programmering 1');
  });

  test('a manual sync imports the personal timetable', () async {
    client.lessons = <skola24.Skola24Lesson>[_lesson()];

    await cubit.setPersonId('T1cs');
    await cubit.syncNow();

    expect(cubit.state.syncState?.activeScope, 'T1cs');
    expect(client.lastSelectionType, skola24.Skola24SelectionType.person);
    expect(client.lastSelection, 'T1cs');
  });

  test(
    'a failed sync reports the error and keeps the previous entries',
    () async {
      client.lessons = <skola24.Skola24Lesson>[_lesson()];

      await cubit.setPersonId('T1cs');
      await cubit.syncNow();
      expect(await _calendarItems(database), hasLength(1));

      client.error = const skola24.Skola24Exception('Network down');
      await cubit.syncNow();

      expect(cubit.state.syncing, isFalse);
      expect(cubit.state.syncError, 'Network down');
      expect(await _calendarItems(database), hasLength(1));
    },
  );

  test('a sync without a selection reports an actionable error', () async {
    await cubit.syncNow();

    expect(cubit.state.syncError, isNotNull);
    expect(cubit.state.syncing, isFalse);
  });

  test('an upstream validation message is reported', () async {
    client.validationMessages = <String>['Felaktigt ID'];

    await cubit.setPersonId('NOT-A-REAL-ID');
    await cubit.syncNow();

    expect(cubit.state.syncError, contains('Felaktigt ID'));
  });

  test('the class list reports an upstream failure', () async {
    client.error = const skola24.Skola24Exception('Offline');

    await cubit.loadClasses();

    expect(cubit.state.loadingClasses, isFalse);
    expect(cubit.state.classListError, 'Offline');
    expect(cubit.state.classes, isEmpty);
  });

  test('the interval and the week range are stored', () async {
    await cubit.setInterval(360);
    await cubit.setWeeksAhead(6);
    await cubit.setWeeksBehind(2);
    await Future<void>.delayed(Duration.zero);

    expect(settingsCubit.state.skola24IntervalMinutes, 360);
    expect(settingsCubit.state.skola24WeeksAhead, 6);
    expect(settingsCubit.state.skola24WeeksBehind, 2);
    expect(cubit.state.intervalMinutes, 360);
    expect(cubit.state.weeksAhead, 6);
    expect(cubit.state.weeksBehind, 2);
  });

  test('the due check follows the persisted interval', () async {
    client.lessons = <skola24.Skola24Lesson>[_lesson()];

    await cubit.setPersonId('T1cs');
    await cubit.syncNow();

    // A fresh synchronization is not due again straight away.
    await cubit.checkDue();
    expect(client.lessonCalls, 1);
  });

  test('turning the calendar import on imports the lessons at once', () async {
    client.lessons = <skola24.Skola24Lesson>[
      _lesson(guidId: 'lesson-1'),
      _lesson(
        guidId: 'lesson-2',
        texts: const <String>['Engelska 5', 'ALT', 'T2'],
      ),
    ];

    await cubit.setPersonId('T1cs');
    expect(await cubit.setEnabled(true), isTrue);
    await _settle();
    // The import is on by default, so the first sync already wrote them.
    expect(await _calendarItems(database), hasLength(2));

    // Turning it off must remove them, and turning it back on must write them
    // again without waiting for the next scheduled sync.
    await settingsCubit.changeSkola24ImportToCalendar(false);
    await _settle();
    expect(await _calendarItems(database), isEmpty);

    await settingsCubit.changeSkola24ImportToCalendar(true);
    await _settle();
    expect(await _calendarItems(database), hasLength(2));

    // The imported items carry the upstream identity of their lesson, because
    // reminders are chosen per lesson rather than per occurrence.
    final managed = await cubit.service.managedItems();
    expect(managed.map((item) => item.lessonGuid).toSet(), <String>{
      'lesson-1',
      'lesson-2',
    });
  });

  test('only the chosen lessons raise a reminder', () async {
    // The cubit in `setUp` has no alarm sink, so reminders are unobservable
    // through it. A fresh one with an alarm cubit is the object under test.
    final alarmCubit = AlarmCubit(await SharedPreferences.getInstance());
    final reminding = Skola24Cubit(
      settingsCubit,
      Skola24Service(database, client: client),
      alarmCubit: alarmCubit,
    );
    addTearDown(alarmCubit.close);
    addTearDown(reminding.close);

    client.lessons = <skola24.Skola24Lesson>[
      _lesson(guidId: 'lesson-1', start: DateTime.now().add(const Duration(days: 2))),
      _lesson(
        guidId: 'lesson-2',
        texts: const <String>['Engelska 5', 'ALT', 'T2'],
        start: DateTime.now().add(const Duration(days: 3)),
      ),
    ];

    await reminding.setPersonId('T1cs');
    expect(await reminding.setEnabled(true), isTrue);
    await _settle();
    // Nothing chosen yet, so every lesson is a subject and both were written
    // as reminder keys.
    expect(settingsCubit.state.skola24NotifiedLessons, isEmpty);
    expect(settingsCubit.state.skola24AlarmEventIds, hasLength(2));

    // Naming one lesson keeps its reminder and drops the other's. The events
    // are keyed by the base64 id of the calendar item, which the service
    // exposes per managed item.
    final byLesson = <String, String>{};
    for (final item in await reminding.service.managedItems()) {
      byLesson[item.lessonGuid] = item.alarmEventId;
    }
    expect(byLesson.keys, <String>{'lesson-1', 'lesson-2'});

    await settingsCubit.changeSkola24NotifiedLessons(const ['lesson-2']);
    await _settle();

    final kept = settingsCubit.state.skola24AlarmEventIds.toSet();
    final chosen = byLesson['lesson-2'];
    expect(chosen, isNotNull, reason: 'the chosen lesson must be imported');
    expect(kept, <String>{chosen!});
  });

  test('out of the box every lesson has a reminder to switch on or off', () async {
    // No offsets are configured and no lesson is named, which is the state a
    // fresh install is in. The offsets default to a non-empty list, so there
    // is something for the per-lesson choice to act on; with an empty default
    // no reminder was ever written and the toggle did nothing.
    expect(settingsCubit.state.skola24AlarmOffsets, isNotEmpty);
    expect(settingsCubit.state.skola24NotifiedLessons, isEmpty);

    final alarmCubit = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(alarmCubit.close);
    final reminding = Skola24Cubit(
      settingsCubit,
      Skola24Service(database, client: client),
      alarmCubit: alarmCubit,
    );
    addTearDown(reminding.close);

    // Ahead of now, because a lesson that already started raises no reminder.
    final start = DateTime.now().add(const Duration(days: 2));
    client.lessons = <skola24.Skola24Lesson>[
      _lesson(guidId: 'lesson-1', start: start),
      _lesson(
        guidId: 'lesson-2',
        texts: const <String>['Engelska 5', 'ALT', 'T2'],
        start: start.add(const Duration(days: 1)),
      ),
    ];

    await reminding.setPersonId('T1cs');
    expect(await reminding.setEnabled(true), isTrue);
    await _settle();

    await reminding.applyImportedAlarms();
    expect(alarmCubit.state.alarms, hasLength(2));
    expect(
      alarmCubit.state.alarms.every((alarm) => alarm.offsetMinutes == 10),
      isTrue,
    );
  });
}

/// Lets the settings listener finish the work a settings change queues.
///
/// The cubit reacts to a change on a stream callback, and the synchronization
/// that follows it chains several awaits, so the write lands several event loop
/// turns later rather than at the next one. Pumping a generous number of turns
/// is enough for the in-memory database and the fake client this suite uses,
/// and it keeps the test off a wall-clock timer that would make it flaky.
Future<void> _settle() async {
  for (var i = 0; i < 200; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<List<Map<String, Object?>>> _calendarItems(
  DatabaseService database,
) async => database.db.query('calendarItems');

skola24.Skola24Lesson _lesson({
  String guidId = 'lesson-1',
  List<String> texts = const <String>['Programmering 1', 'SJK', 'T13'],
  DateTime? start,
}) {
  final date = start ?? DateTime(2026, 11, 23, 8, 10);
  return skola24.Skola24Lesson(
    guidId: guidId,
    texts: texts,
    start: date,
    end: date.add(const Duration(hours: 3, minutes: 20)),
    dayOfWeekNumber: date.weekday,
  );
}

final class _FakeSkola24Client implements skola24.Skola24ScheduleClient {
  @override
  bool get resolvesSchoolConfiguration => false;

  List<skola24.Skola24Class> classes = const [];
  List<skola24.Skola24Lesson> lessons = const [];
  List<String> validationMessages = const [];
  Object? error;
  skola24.Skola24SelectionType? lastSelectionType;
  String? lastSelection;
  int lessonCalls = 0;

  @override
  Future<String> fetchScope(String host, String schoolName) async => 'scope';

  @override
  Future<List<skola24.Skola24School>> fetchUnits(
    String scope,
    String host,
  ) async => const [
    skola24.Skola24School(
      unitGuid: 'unit-guid',
      unitId: 'Göteborgs Tekniska College',
    ),
  ];

  @override
  Future<List<skola24.Skola24SchoolYear>> fetchSchoolYears(
    String scope,
    String host,
  ) async => const [
    skola24.Skola24SchoolYear(
      guid: 'year-guid',
      name: 'Innevarande',
      from: null,
      to: null,
    ),
  ];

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
    final currentError = error;
    if (currentError != null) throw currentError;
    return id;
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
    lessonCalls += 1;
    lastSelectionType = selectionType;
    lastSelection = selection;
    final currentError = error;
    if (currentError != null) throw currentError;
    return skola24.Skola24RenderResult(
      lessons: lessons,
      validationMessages: validationMessages,
    );
  }
}
