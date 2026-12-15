
import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A client that counts its calls and answers per class.
///
/// The count is the point of the test: a cached read must not reach the
/// school site again.
final class _CountingClient implements gtc.GtcScheduleClient {
  final Map<String, gtc.GtcSchedule> schedules = {};
  int fetchScheduleCalls = 0;

  @override
  Future<List<gtc.GtcClass>> fetchClasses() async => const [];

  @override
  Future<gtc.GtcSchedule> fetchSchedule(String classCode) async {
    fetchScheduleCalls++;
    final schedule = schedules[classCode];
    if (schedule == null) {
      throw StateError('No fake schedule was configured for $classCode.');
    }
    return schedule;
  }
}

gtc.GtcSchedule _schedule(String classCode, String title) => gtc.GtcSchedule(
  classCode: classCode,
  items: <gtc.GtcScheduleItem>[
    gtc.GtcScheduleItem(
      date: DateTime(2026, 9, 3),
      activity: gtc.GtcActivity(
        id: 'activity-1',
        title: title,
        type: gtc.GtcActivityType.exam,
        teacher: 'Ada Lovelace',
        registrationTimestamp: DateTime(2026, 8, 18, 10, 15),
      ),
    ),
  ],
);

void main() {
  setupAPI();
  sqfliteFfiInit();

  late DatabaseService database;
  late SettingsCubit settingsCubit;
  late _CountingClient client;
  late GtcCubit cubit;
  late GtcService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    database = DatabaseService(
      ({name = '', version, onUpgrade, onCreate}) =>
          databaseFactoryFfi.openDatabase(
            inMemoryDatabasePath,
            options: OpenDatabaseOptions(
              version: version,
              onUpgrade: onUpgrade,
              onCreate: onCreate,
              singleInstance: false,
            ),
          ),
    );
    await database.setup('test');
    settingsCubit = SettingsCubit(await SharedPreferences.getInstance());
    client = _CountingClient();
    service = GtcService(database, client: client);
    cubit = GtcCubit(settingsCubit, service);
  });

  tearDown(() async {
    await cubit.close();
    await settingsCubit.close();
    await database.db.close();
  });

  test('the tests tab is served from the cache until a refresh is asked for',
      () async {
    await settingsCubit.changeGtcClassCode('T1b');
    client.schedules['T1b'] = _schedule('T1b', 'Maths');

    await cubit.loadTests();
    expect(client.fetchScheduleCalls, 1);
    expect(cubit.state.testDays, hasLength(1));

    // Entering the tab again is not a reason to hit the school site.
    await cubit.loadTests();
    expect(client.fetchScheduleCalls, 1);
    expect(cubit.state.testDays.single.tests, isNotEmpty);

    // A deliberate refresh goes upstream.
    await cubit.loadTests(force: true);
    expect(client.fetchScheduleCalls, 2);
  });

  test('changing class fetches that class instead of showing the old one',
      () async {
    await settingsCubit.changeGtcClassCode('T1b');
    client.schedules['T1b'] = _schedule('T1b', 'Maths');
    client.schedules['T2a'] = _schedule('T2a', 'Physics');

    await cubit.loadTests();
    expect(client.fetchScheduleCalls, 1);
    expect(cubit.state.testDays.single.tests.single.name, 'Maths');

    await settingsCubit.changeGtcClassCode('T2a');

    await cubit.loadTests();
    expect(client.fetchScheduleCalls, 2);
    // The new class's tests, not the ones cached for the previous class.
    expect(cubit.state.testDays.single.tests.single.name, 'Physics');

    // And the cache now serves the new class.
    await cubit.loadTests();
    expect(client.fetchScheduleCalls, 2);
  });

  test('the service cache is empty for a class it has not fetched', () async {
    expect(service.lastTests('T1b'), isEmpty);

    client.schedules['T1b'] = _schedule('T1b', 'Maths');
    await service.fetchTests(classCode: 'T1b');

    expect(service.lastTests('T1b'), hasLength(1));
    // A different class must never be served the cached tests of another.
    expect(service.lastTests('T2a'), isEmpty);
  });
}
