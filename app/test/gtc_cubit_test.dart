import 'dart:async';

import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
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
  late _FakeGtcClient client;
  late GtcCubit cubit;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    database = DatabaseService(_openTestDatabase);
    await database.setup('test');
    settingsCubit = SettingsCubit(await SharedPreferences.getInstance());
    client = _FakeGtcClient();
    cubit = GtcCubit(settingsCubit, GtcService(database, client: client));
  });

  tearDown(() async {
    await cubit.close();
    await settingsCubit.close();
    await database.db.close();
  });

  test('class choices are sorted and can be selected', () async {
    client.classes = const <gtc.GtcClass>[
      gtc.GtcClass(code: 'T1b', displayName: 'T1b'),
      gtc.GtcClass(code: 'Söder', displayName: 'Söder'),
      gtc.GtcClass(code: 'A1', displayName: 'A1'),
    ];

    await cubit.loadClasses();

    expect(cubit.state.classes.map((item) => item.code), <String>[
      'A1',
      'Söder',
      'T1b',
    ]);
    expect(await cubit.setEnabled(true), isFalse);

    await cubit.setClass('Söder');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.selectedClassCode, 'Söder');
  });

  test('invalid class codes cannot be selected', () async {
    await expectLater(cubit.setClass('../T1b'), throwsA(isA<ArgumentError>()));
    expect(cubit.state.selectedClassCode, isEmpty);
  });

  test('disabling synchronization retains imported entries', () async {
    client.schedule = gtc.GtcSchedule(
      classCode: 'T1b',
      items: const <gtc.GtcScheduleItem>[],
    );
    await cubit.setClass('T1b');
    await cubit.syncNow();
    expect(await _calendarItems(database), isEmpty);

    client.schedule = gtc.GtcSchedule(
      classCode: 'T1b',
      items: <gtc.GtcScheduleItem>[
        gtc.GtcScheduleItem(
          date: DateTime(2026, 10, 30),
          activity: gtc.GtcActivity(
            id: 'activity-1',
            title: 'Prov',
            type: gtc.GtcActivityType.exam,
          ),
        ),
      ],
    );
    await cubit.syncNow();
    expect(await _calendarItems(database), hasLength(1));

    expect(await cubit.setEnabled(true), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(await cubit.setEnabled(false), isTrue);
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.enabled, isFalse);
    expect(await _calendarItems(database), hasLength(1));
  });

  test('a failed update can recover on the next manual attempt', () async {
    client.schedule = gtc.GtcSchedule(
      classCode: 'T1b',
      items: const <gtc.GtcScheduleItem>[],
    );
    await cubit.setClass('T1b');
    await Future<void>.delayed(Duration.zero);

    client.error = const gtc.GtcException('offline');
    await cubit.syncNow();
    expect(cubit.state.syncing, isFalse);
    expect(cubit.state.syncError, contains('offline'));

    client.error = null;
    await cubit.syncNow();
    expect(cubit.state.syncing, isFalse);
    expect(cubit.state.syncError, isNull);
    expect(cubit.state.syncState?.activeScope, 'T1b');
  });

  test('a manual update stores the selected Unicode class', () async {
    client.schedule = gtc.GtcSchedule(
      classCode: 'Söder',
      items: <gtc.GtcScheduleItem>[
        gtc.GtcScheduleItem(
          date: DateTime(2026, 10, 30),
          activity: gtc.GtcActivity(
            id: 'activity-1',
            title: 'Prov',
            type: gtc.GtcActivityType.exam,
          ),
        ),
      ],
    );

    await cubit.setClass('Söder');
    await Future<void>.delayed(Duration.zero);
    await cubit.syncNow();

    expect(cubit.state.syncing, isFalse);
    expect(cubit.state.syncState?.activeScope, 'Söder');
    expect(cubit.state.syncError, isNull);
  });

  test('a test reminder is placed on the day of the test', () async {
    // The upstream schedule gives a test a calendar date and no time of day, so
    // the imported item starts at midnight. Subtracting an offset from that
    // used to put the reminder at twenty to midnight the evening *before*,
    // which is not a time anyone wants to be told about tomorrow's exam.
    final testDay = DateTime.now().add(const Duration(days: 3));
    client.schedule = gtc.GtcSchedule(
      classCode: 'T1b',
      items: <gtc.GtcScheduleItem>[
        gtc.GtcScheduleItem(
          date: DateTime(testDay.year, testDay.month, testDay.day),
          activity: gtc.GtcActivity(
            id: 'activity-1',
            title: 'Matematik 5, skriftlig',
            type: gtc.GtcActivityType.exam,
          ),
        ),
      ],
    );

    await cubit.setClass('T1b');
    await cubit.syncNow();

    // The cubit under test carries the alarm sink, so the reminder is visible.
    final alarms = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(alarms.close);
    final reminding = GtcCubit(
      settingsCubit,
      GtcService(database, client: client),
      alarmCubit: alarms,
    );
    addTearDown(reminding.close);
    await settingsCubit.changeGtcClassCode('T1b');
    await settingsCubit.changeGtcEnabled(true);
    await _pump();
    await reminding.applyImportedAlarms();

    expect(alarms.state.alarms, hasLength(1));
    final alarm = alarms.state.alarms.single;
    final times = settingsCubit.state.gtcAlarmTimes;
    expect(alarm.date.year, testDay.year);
    expect(alarm.date.month, testDay.month);
    expect(alarm.date.day, testDay.day);
    expect(alarm.date.hour, times[testDay.weekday - 1] ~/ 60);
    expect(alarm.date.minute, times[testDay.weekday - 1] % 60);
    // A reminder placed at a time of day is not "before" anything.
    expect(alarm.offsetMinutes, isNull);
  });

  test('choosing another time of day moves the test reminder', () async {
    final testDay = DateTime.now().add(const Duration(days: 3));
    client.schedule = gtc.GtcSchedule(
      classCode: 'T1b',
      items: <gtc.GtcScheduleItem>[
        gtc.GtcScheduleItem(
          date: DateTime(testDay.year, testDay.month, testDay.day),
          activity: gtc.GtcActivity(
            id: 'activity-1',
            title: 'Prov',
            type: gtc.GtcActivityType.exam,
          ),
        ),
      ],
    );

    final alarms = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(alarms.close);
    final reminding = GtcCubit(
      settingsCubit,
      GtcService(database, client: client),
      alarmCubit: alarms,
    );
    addTearDown(reminding.close);

    await settingsCubit.changeGtcClassCode('T1b');
    await settingsCubit.changeGtcEnabled(true);
    await _pump();
    await reminding.applyImportedAlarms();
    expect(alarms.state.alarms.single.date.hour, 7);

    // Changing the setting alone is not enough: the reminder has to be rebuilt.
    await settingsCubit.changeGtcAlarmTime(testDay.weekday, 6 * 60 + 15);
    await _pump();

    expect(alarms.state.alarms, hasLength(1));
    expect(alarms.state.alarms.single.date.hour, 6);
    expect(alarms.state.alarms.single.date.minute, 15);
  });

  test('each weekday can have its own reminder time', () async {
    // A school morning can ring later than a weekend one. The example the
    // setting exists for: 07:30 on weekdays and 13:37 at the weekend.
    final testDay = DateTime.now().add(const Duration(days: 3));
    client.schedule = gtc.GtcSchedule(
      classCode: 'T1b',
      items: <gtc.GtcScheduleItem>[
        gtc.GtcScheduleItem(
          date: DateTime(testDay.year, testDay.month, testDay.day),
          activity: gtc.GtcActivity(
            id: 'activity-1',
            title: 'Prov',
            type: gtc.GtcActivityType.exam,
          ),
        ),
      ],
    );

    final alarms = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(alarms.close);
    final reminding = GtcCubit(
      settingsCubit,
      GtcService(database, client: client),
      alarmCubit: alarms,
    );
    addTearDown(reminding.close);

    // One time for every day, which is the shape most people want.
    for (var weekday = 1; weekday <= 7; weekday++) {
      await settingsCubit.changeGtcAlarmTime(weekday, 7 * 60 + 30);
    }
    expect(settingsCubit.state.gtcAlarmTimes.toSet(), <int>{450});

    await settingsCubit.changeGtcClassCode('T1b');
    await settingsCubit.changeGtcEnabled(true);
    await _pump();
    await reminding.applyImportedAlarms();
    expect(alarms.state.alarms.single.date.hour, 7);
    expect(alarms.state.alarms.single.date.minute, 30);

    // Saturday and Sunday move to a quarter to two in the afternoon, and the
    // reminder for a weekend test follows its own day rather than the shared
    // one.
    await settingsCubit.changeGtcAlarmTime(DateTime.saturday, 13 * 60 + 37);
    await settingsCubit.changeGtcAlarmTime(DateTime.sunday, 13 * 60 + 37);
    await _pump();

    expect(
      settingsCubit.state.gtcAlarmTimes[DateTime.saturday - 1],
      13 * 60 + 37,
    );
    await reminding.applyImportedAlarms();
    final expected = testDay.weekday == DateTime.saturday ||
            testDay.weekday == DateTime.sunday
        ? 13
        : 7;
    expect(alarms.state.alarms.single.date.hour, expected);
  });
}

/// Lets a settings change reach the cubits that listen to it.
Future<void> _pump() async {
  for (var i = 0; i < 300; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<List<Map<String, Object?>>> _calendarItems(
  DatabaseService database,
) async => database.db.query('calendarItems');

final class _FakeGtcClient implements gtc.GtcScheduleClient {
  List<gtc.GtcClass> classes = const [];
  gtc.GtcSchedule? schedule;
  Object? error;

  @override
  Future<List<gtc.GtcClass>> fetchClasses() async => classes;

  @override
  Future<gtc.GtcSchedule> fetchSchedule(String classCode) async {
    final currentError = error;
    if (currentError != null) throw currentError;
    final currentSchedule = schedule;
    if (currentSchedule == null) {
      throw StateError('No fake schedule was configured.');
    }
    return currentSchedule;
  }
}
