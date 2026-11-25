import 'dart:async';

import 'package:flow/api/storage/gtc/service.dart';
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
    cubit = GtcCubit(
      settingsCubit,
      GtcService(database, client: client),
    );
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

    expect(
      cubit.state.classes.map((item) => item.code),
      <String>['A1', 'Söder', 'T1b'],
    );
    expect(await cubit.setEnabled(true), isFalse);

    await cubit.setClass('Söder');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.selectedClassCode, 'Söder');
  });

  test('invalid class codes cannot be selected', () async {
    await expectLater(
      cubit.setClass('../T1b'),
      throwsA(isA<ArgumentError>()),
    );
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
