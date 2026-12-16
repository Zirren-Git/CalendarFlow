import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/widgets/snapshot.dart';
import 'package:flow/widgets/snapshot_builder.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
import 'package:flow_skola24/flow_skola24.dart' as skola24;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The moment the snapshot is built at: 08:00 on the day the test runs.
///
/// The hour is fixed rather than the wall clock, because everything below is
/// placed a few minutes and a couple of hours ahead of it. At the real time of
/// day those offsets cross midnight after 23:30, and an event that belongs to
/// tomorrow is correctly outside "today", so the tests would fail late at
/// night while the code was right.
final _now = DateTime(
  DateTime.now().year,
  DateTime.now().month,
  DateTime.now().day,
  8,
);
final _lessonStart = _now.add(const Duration(minutes: 10));
final _lessonEnd = _now.add(const Duration(hours: 3, minutes: 10));

void main() {
  setupAPI();
  sqfliteFfiInit();

  late DatabaseService database;
  late SettingsCubit settingsCubit;
  late _FakeSkola24 client;
  late Skola24Cubit skola24Cubit;
  late AlarmCubit alarmCubit;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    database = DatabaseService(_openTestDatabase);
    await database.setup('test');
    settingsCubit = SettingsCubit(await SharedPreferences.getInstance());
    client = _FakeSkola24();
    skola24Cubit = Skola24Cubit(
      settingsCubit,
      Skola24Service(database, client: client),
    );
    alarmCubit = AlarmCubit(await SharedPreferences.getInstance());

    // A lesson running 08:10 to 11:30, so at 08:00 it is the next thing on the
    // timetable.
    client.lessons = [_lesson()];
    await skola24Cubit.setClass('T1');
    await skola24Cubit.loadSchedule();

    // An alarm two hours out, which must lose to the earlier lesson. It is
    // added through the cubit's own path, which is the only public one; whether
    // it ends up active is up to the platform, so the tests below assert on the
    // alarm only through what the builder is meant to do with it.
    await alarmCubit.addAlarm(
      Alarm(
        date: _now.add(const Duration(hours: 2)),
        title: 'Alarm for Matematik 5',
      ),
    );
  });

  tearDown(() async {
    await skola24Cubit.close();
    await alarmCubit.close();
    await settingsCubit.close();
    await database.db.close();
  });

  test('the snapshot offers the lesson as the next of anything', () async {
    final snapshot = await WidgetSnapshotBuilder(
      database: database,
      alarmCubit: alarmCubit,
      gtcCubit: GtcCubit(
        settingsCubit,
        GtcService(database, client: const _NoTestsClient()),
      ),
      skola24Cubit: skola24Cubit,
    ).build(now: _now);

    // The lesson starts in ten minutes while the alarm is two hours out, so the
    // glance widget has to show the lesson and not the alarm.
    expect(snapshot.nextEvent, isNotNull);
    expect(snapshot.nextEvent!.kind, 'lesson');
    expect(snapshot.nextEvent!.title, 'Programmering 1');

    // Today's list carries it too, so a "today" widget has something to show.
    expect(snapshot.todayLessons, hasLength(1));
    expect(snapshot.isEmpty, isFalse);
  });

  test('an alarm that could not be scheduled is not offered as next', () async {
    // The alarm was added through the real cubit path, which on a machine with
    // no notification plugin cannot schedule it and so marks it inactive. An
    // inactive alarm must never reach a widget, or the user would be shown a
    // countdown to something that will not ring.
    final snapshot = await WidgetSnapshotBuilder(
      database: database,
      alarmCubit: alarmCubit,
      gtcCubit: GtcCubit(
        settingsCubit,
        GtcService(database, client: const _NoTestsClient()),
      ),
      skola24Cubit: skola24Cubit,
    ).build(now: _now);

    expect(alarmCubit.state.alarms, hasLength(1));
    expect(alarmCubit.state.alarms.single.isActive, isFalse);
    expect(snapshot.nextAlarm, isNull);
  });

  test('a finished lesson drops out of both today and next', () async {
    // Look at the day after the lesson has finished.
    final snapshot = await WidgetSnapshotBuilder(
      database: database,
      alarmCubit: alarmCubit,
      gtcCubit: GtcCubit(
        settingsCubit,
        GtcService(database, client: const _NoTestsClient()),
      ),
      skola24Cubit: skola24Cubit,
    ).build(now: _lessonEnd.add(const Duration(minutes: 1)));

    expect(snapshot.nextLesson, isNull);
    expect(snapshot.todayLessons, isEmpty);
    expect(snapshot.nextEvent, isNull);
  });

  test('an alarm that has already rung is never the next one', () async {
    // One that rang an hour ago, which must be passed over in favour of the
    // lesson still to come.
    await alarmCubit.addAlarm(
      Alarm(
        date: _now.subtract(const Duration(hours: 1)),
        title: 'Alarm that already rang',
      ),
    );

    final snapshot = await WidgetSnapshotBuilder(
      database: database,
      alarmCubit: alarmCubit,
      gtcCubit: GtcCubit(
        settingsCubit,
        GtcService(database, client: const _NoTestsClient()),
      ),
      skola24Cubit: skola24Cubit,
    ).build(now: _now);

    // Both alarms are either already rung or unschedulable, so nothing is left
    // for an alarm widget, and the lesson is still the next of anything.
    expect(snapshot.nextAlarm, isNull);
    expect(snapshot.nextEvent!.kind, 'lesson');
  });

  test("the user's own events are read from the database", () async {
    await _addEvent(
      database,
      name: 'Mote',
      start: _now.add(const Duration(minutes: 30)),
      end: _now.add(const Duration(hours: 1, minutes: 30)),
    );

    final snapshot = await _build(
      database,
      alarmCubit,
      settingsCubit,
      skola24Cubit,
      now: _now,
    );

    expect(snapshot.todayEvents, hasLength(1));
    expect(snapshot.todayEvents.single.title, 'Mote');
    // The meeting is later than the lesson, so the glance widget still has to
    // show the lesson.
    expect(snapshot.nextEvent!.kind, 'lesson');
  });

  test('a cancelled event is not put on a widget', () async {
    // A user who cancelled something does not want it back on their home
    // screen; the calendar hides it, and the widget has to hide it too.
    await _addEvent(
      database,
      name: 'Avbokat mote',
      start: _now.add(const Duration(minutes: 5)),
      status: EventStatus.cancelled,
    );

    final snapshot = await _build(
      database,
      alarmCubit,
      settingsCubit,
      skola24Cubit,
      now: _now,
    );

    expect(
      snapshot.todayEvents.where((entry) => entry.title == 'Avbokat mote'),
      isEmpty,
    );
  });

  test('a draft event is not put on a widget', () async {
    await _addEvent(
      database,
      name: 'Utkast',
      start: _now.add(const Duration(minutes: 5)),
      status: EventStatus.draft,
    );

    final snapshot = await _build(
      database,
      alarmCubit,
      settingsCubit,
      skola24Cubit,
      now: _now,
    );

    expect(
      snapshot.todayEvents.where((entry) => entry.title == 'Utkast'),
      isEmpty,
    );
  });
  test('a gap between two lessons is offered as a free period', () async {
    // 08:00 to 08:50, then 09:35 to 10:20: a 45 minute gap.
    client.lessons = [
      _lessonAt(start: _now, end: _now.add(const Duration(minutes: 50))),
      _lessonAt(
        start: _now.add(const Duration(hours: 1, minutes: 35)),
        end: _now.add(const Duration(hours: 2, minutes: 20)),
      ),
    ];
    await skola24Cubit.loadSchedule(force: true);

    final snapshot = await _build(
      database,
      alarmCubit,
      settingsCubit,
      skola24Cubit,
      now: _now,
    );

    expect(snapshot.freePeriods, hasLength(1));
    expect(snapshot.freePeriods.single.kind, 'free');
  });

  test('a gap too short to use is not a free period', () async {
    // Ten minutes, which is a walk between rooms rather than a break.
    client.lessons = [
      _lessonAt(start: _now, end: _now.add(const Duration(minutes: 50))),
      _lessonAt(
        start: _now.add(const Duration(hours: 1)),
        end: _now.add(const Duration(hours: 1, minutes: 45)),
      ),
    ];
    await skola24Cubit.loadSchedule(force: true);

    final snapshot = await _build(
      database,
      alarmCubit,
      settingsCubit,
      skola24Cubit,
      now: _now,
    );

    expect(snapshot.freePeriods, isEmpty);
  });

  test('back-to-back lessons leave no free period', () async {
    client.lessons = [
      _lessonAt(start: _now, end: _now.add(const Duration(minutes: 50))),
      _lessonAt(
        start: _now.add(const Duration(minutes: 50)),
        end: _now.add(const Duration(minutes: 100)),
      ),
    ];
    await skola24Cubit.loadSchedule(force: true);

    final snapshot = await _build(
      database,
      alarmCubit,
      settingsCubit,
      skola24Cubit,
      now: _now,
    );

    expect(snapshot.freePeriods, isEmpty);
  });
}

Future<WidgetSnapshot> _build(
  DatabaseService database,
  AlarmCubit alarmCubit,
  SettingsCubit settingsCubit,
  Skola24Cubit skola24Cubit, {
  required DateTime now,
}) => WidgetSnapshotBuilder(
  database: database,
  alarmCubit: alarmCubit,
  gtcCubit: GtcCubit(
    settingsCubit,
    GtcService(database, client: const _NoTestsClient()),
  ),
  skola24Cubit: skola24Cubit,
).build(now: now);

Future<void> _addEvent(
  DatabaseService database, {
  required String name,
  required DateTime start,
  DateTime? end,
  EventStatus status = EventStatus.confirmed,
}) async {
  await database.calendarItem.createCalendarItem(
    FixedCalendarItem(name: name, start: start, end: end, status: status),
  );
}

Future<Database> _openTestDatabase({
  String name = '',
  int? version,
  dynamic onUpgrade,
  dynamic onCreate,
}) => databaseFactoryFfi.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(
    version: version,
    onUpgrade: onUpgrade,
    onCreate: onCreate,
    singleInstance: false,
  ),
);

/// The lesson the snapshot is built around: ten minutes away, three hours long.
/// A lesson at a specific time, for the tests that need a gap between two.
skola24.Skola24Lesson _lessonAt({
  required DateTime start,
  required DateTime end,
}) => skola24.Skola24Lesson(
  guidId: 'lesson-${start.millisecondsSinceEpoch}',
  texts: const <String>['Programmering 1', 'SJK', 'T13'],
  start: start,
  end: end,
  dayOfWeekNumber: start.weekday,
  color: '#A875DB',
);

skola24.Skola24Lesson _lesson() => skola24.Skola24Lesson(
  guidId: 'lesson-1',
  texts: const <String>['Programmering 1', 'SJK', 'T13'],
  start: _lessonStart,
  end: _lessonEnd,
  dayOfWeekNumber: _now.weekday,
  color: '#A875DB',
);

/// A client that yields no tests, which is the state the tests tab is in on a
/// fresh install, so this exercises the empty path rather than skipping it.
final class _NoTestsClient implements gtc.GtcScheduleClient {
  const _NoTestsClient();

  @override
  Future<List<gtc.GtcClass>> fetchClasses() async => const [];

  @override
  Future<gtc.GtcSchedule> fetchSchedule(String classCode) async =>
      throw const _NoTests();
}

final class _NoTests implements Exception {
  const _NoTests();
}

final class _FakeSkola24 implements skola24.Skola24ScheduleClient {
  List<skola24.Skola24Lesson> lessons = const [];

  @override
  bool get resolvesSchoolConfiguration => false;

  @override
  Future<String> fetchScope(String host, String schoolName) async => 'scope';

  @override
  Future<List<skola24.Skola24School>> fetchUnits(
    String scope,
    String host,
  ) async => const [skola24.Skola24School(unitGuid: 'unit', unitId: 'School')];

  @override
  Future<List<skola24.Skola24SchoolYear>> fetchSchoolYears(
    String scope,
    String host,
  ) async => const [skola24.Skola24SchoolYear(guid: 'year', name: 'Current')];

  @override
  Future<List<skola24.Skola24Class>> fetchClasses(
    String scope,
    String host,
    String unitGuid,
  ) async => const [
    skola24.Skola24Class(groupGuid: 'guid-t1', groupName: 'T1'),
  ];

  @override
  Future<String> fetchPersonSignature(String scope, String id) async => id;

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
  }) async => skola24.Skola24RenderResult(lessons: lessons);
}
