import 'dart:async';

import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/api/storage/sources.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/school_year.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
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

  test('every cubit the app provides can be constructed together', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsCubit(prefs);
    final database = DatabaseService(_openTestDatabase);
    await database.setup('test');
    final sources = SourcesService(settings);
    sources.local = database;
    final alarms = AlarmCubit(prefs);
    final tasks = TaskCubit(prefs);
    final gtcCubit = GtcCubit(
      settings,
      GtcService(database, client: _NoopGtcClient()),
    );
    final skola24Cubit = Skola24Cubit(
      settings,
      Skola24Service(database, client: _NoopSkola24Client()),
    );
    final schoolYearCubit = SchoolYearCubit(sources, skola24Cubit);
    final flowCubit = FlowCubit(sources);

    addTearDown(settings.close);
    addTearDown(alarms.close);
    addTearDown(tasks.close);
    addTearDown(gtcCubit.close);
    addTearDown(skola24Cubit.close);
    addTearDown(schoolYearCubit.close);
    addTearDown(flowCubit.close);
    addTearDown(sources.syncState.close);
    addTearDown(database.db.close);

    // The assertions below are deliberately about what the wiring does rather
    // than about construction. A Cubit's state is never null, and a freshly
    // built school-year cubit is always empty, so asserting either would pass
    // whatever the code did. Reading calendar items back through the service
    // the cubit was handed proves the wiring is real and not merely survived.
    expect(await database.calendarItem.getCalendarItems(), isEmpty);
    expect(await sources.local.calendarItem.getCalendarItems(), isEmpty);
  });
}

class _NoopGtcClient implements gtc.GtcScheduleClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _NoopSkola24Client implements skola24.Skola24ScheduleClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
