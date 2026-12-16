import 'dart:async';

import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/api/storage/sources.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/pages/onboarding/onboarding_page.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_api/services/source.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
import 'package:flow_skola24/flow_skola24.dart' as skola24;

Future<Database> _never({
  String name = '',
  int? version,
  FutureOr<void> Function(Database, int, int)? onUpgrade,
  FutureOr<void> Function(Database, int)? onCreate,
}) => throw StateError('a widget test must not open a database');

final class _SourcesWithoutDatabase extends SourcesService {
  _SourcesWithoutDatabase(super.settingsCubit);

  @override
  SourceService getSource(String source) => _StubSourceService();
}

final class _StubSourceService extends SourceService {
  _StubSourceService();
}

final class _FakeGtcClient implements gtc.GtcScheduleClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

final class _FakeSkola24Client implements skola24.Skola24ScheduleClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  setupAPI();
  sqfliteFfiInit();

  testWidgets('the first-run guide completes and leaves onboarding on', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsCubit(prefs);
    addTearDown(settings.close);
    final sources = _SourcesWithoutDatabase(settings);
    addTearDown(sources.syncState.close);
    final alarms = AlarmCubit(prefs);
    addTearDown(alarms.close);
    final tasks = TaskCubit(prefs);
    addTearDown(tasks.close);

    // The services hold a DatabaseService that is never set up, so no database
    // is ever opened. A widget test cannot hold one: the testWidgets binding
    // never returns once a database is open, whatever else is in the tree.
    final database = DatabaseService(_never);
    final gtcCubit = GtcCubit(
      settings,
      GtcService(database, client: _FakeGtcClient()),
    );
    addTearDown(gtcCubit.close);
    final skola24Cubit = Skola24Cubit(
      settings,
      Skola24Service(database, client: _FakeSkola24Client()),
    );
    addTearDown(skola24Cubit.close);
    final flowCubit = FlowCubit(sources);
    addTearDown(flowCubit.close);

    expect(settings.state.onboardingCompleted, isFalse);

    var landedHome = false;
    final router = GoRouter(
      initialLocation: '/onboarding',
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (_, _) => const OnboardingPage(),
        ),
        GoRoute(
          path: '/',
          builder: (_, _) {
            landedHome = true;
            return const _Home();
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: alarms),
          BlocProvider.value(value: tasks),
          BlocProvider<GtcCubit>.value(value: gtcCubit),
          BlocProvider<Skola24Cubit>.value(value: skola24Cubit),
          BlocProvider<FlowCubit>.value(value: flowCubit),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (var step = 0; step < 12; step++) {
      if (landedHome) break;
      final element = tester.element(find.byType(OnboardingPage));
      final localizations = AppLocalizations.of(element);
      final finish = find.text(localizations.onboardingFinish);
      final skip = find.text(localizations.onboardingSkip);
      final next = find.text(localizations.next);
      if (finish.evaluate().isNotEmpty) {
        await tester.tap(finish.first, warnIfMissed: false);
        await tester.pumpAndSettle();
        break;
      }
      if (skip.evaluate().isNotEmpty) {
        await tester.tap(skip.first, warnIfMissed: false);
        await tester.pumpAndSettle();
        continue;
      }
      if (next.evaluate().isEmpty) break;
      await tester.tap(next.first, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    expect(landedHome, isTrue);
    expect(settings.state.onboardingCompleted, isTrue);
  });
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => const SizedBox();
}
