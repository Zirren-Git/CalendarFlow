import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/main.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/pages/onboarding/onboarding_page.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
import 'package:flow_skola24/flow_skola24.dart' as skola24;
import 'package:flow/api/storage/sources.dart';
import 'package:material_leap/material_leap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _open({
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

/// Whether a user sees the first-run guide is decided entirely by the router's
/// redirect, so that redirect is what gets tested — through the router the app
/// actually uses, rather than a second copy of the rules.
void main() {
  setUp(() => setupAPI());

  testWidgets('a first run lands on the onboarding guide', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsCubit(prefs);

    await tester.pumpWidget(_App(settings: settings, prefs: prefs));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsOneWidget,
        reason: 'a new install must be walked through the guide');
    // The buttons are what leave the guide, so seeing them proves the screen is
    // live rather than a redirect loop.
    expect(find.text('Skip'), findsOneWidget);

    await _close(settings, tester);
  });

  testWidgets('a returning user lands on the overview, not the guide', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsCubit(prefs);
    await settings.completeOnboarding();
    expect(settings.state.onboardingCompleted, isTrue);

    await tester.pumpWidget(_App(settings: settings, prefs: prefs));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsNothing);
    // The redirect lands on '/', which is the overview; both the drawer and the
    // app bar label it, so the route is what says which screen is up.
    expect(appRouter.state.matchedLocation, '/');
    expect(find.text('Overview'), findsAtLeastNWidgets(1));

    await _close(settings, tester);
  });

  testWidgets('the guide can be reopened deliberately, and not otherwise', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsCubit(prefs);
    await settings.completeOnboarding();

    await tester.pumpWidget(_App(settings: settings, prefs: prefs));
    await tester.pumpAndSettle();

    // An unattended visit is bounced straight back.
    appRouter.go('/onboarding');
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsNothing);

    // Asking for it explicitly is allowed, which is how Settings reopens it.
    appRouter.go('/onboarding?source=settings');
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsOneWidget);

    await _close(settings, tester);
  });
}

Future<void> _close(SettingsCubit settings, WidgetTester tester) async {
  // The router holds a route for the page just left, so pump it out before the
  // settings cubit goes away underneath it.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
  await settings.close();
}

/// The app around the real router: the providers the redirect reads, and the
/// localisations the pages draw.
/// A sources service whose local database is in memory.
///
/// The hub reads the calendar items, the notes, the people and the places
/// through this service, so a redirect test that lands on '/' needs one.
SourcesService _sources(SettingsCubit settings) {
  final service = SourcesService(settings);
  service.local = DatabaseService(_open);
  return service;
}

class _App extends StatelessWidget {
  const _App({required this.settings, required this.prefs});

  final SettingsCubit settings;
  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<SettingsCubit>.value(value: settings),
        BlocProvider<AlarmCubit>.value(value: AlarmCubit(prefs)),
        BlocProvider<TaskCubit>.value(value: TaskCubit(prefs)),
        BlocProvider<GtcCubit>(
          create: (_) => GtcCubit(
            settings,
            GtcService(DatabaseService(_open), client: const _NoTests()),
          ),
        ),
        BlocProvider<Skola24Cubit>(
          create: (_) => Skola24Cubit(
            settings,
            Skola24Service(DatabaseService(_open), client: _NoLessons()),
          ),
        ),
        // The Planner hub reads the flow cubit, so the router test has to supply
        // one. The service is stubbed with an in-memory database, which is the
        // same pattern the cubits above already use.
        RepositoryProvider.value(
          value: FlowCubit(_sources(settings)),
        ),
      ],
      child: MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          LeapLocalizations.delegate,
        ],
        routerConfig: appRouter,
      ),
    );
  }
}

final class _NoTests implements gtc.GtcScheduleClient {
  const _NoTests();

  @override
  Future<List<gtc.GtcClass>> fetchClasses() async => const [];

  @override
  Future<gtc.GtcSchedule> fetchSchedule(String classCode) async =>
      throw StateError('no schedule');
}

final class _NoLessons implements skola24.Skola24ScheduleClient {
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
  ) async => const [skola24.Skola24SchoolYear(guid: 'year', name: 'Now')];

  @override
  Future<List<skola24.Skola24Class>> fetchClasses(
    String scope,
    String host,
    String unitGuid,
  ) async => const [skola24.Skola24Class(groupGuid: 'g', groupName: 'T1cs')];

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
  }) async => skola24.Skola24RenderResult(lessons: const []);
}
