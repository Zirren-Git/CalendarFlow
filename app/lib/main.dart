import 'dart:async';
import 'dart:io';

import 'package:args/args.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/school_year.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/api/storage/gtc/background.dart';
import 'package:flow/api/storage/gtc/client.dart';
import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/background.dart';
import 'package:flow/api/storage/skola24/client.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/api/directory.dart';
import 'package:flow/api/storage/sources.dart';
import 'package:flow/widgets/snapshot_builder.dart';
import 'package:flow/widgets/update_gate.dart';
import 'package:flow/widgets/widget_sync.dart';
import 'package:flow/pages/calendar/filter.dart';
import 'package:flow/pages/settings/home.dart';
import 'package:flow/theme.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:go_router/go_router.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_leap/l10n/leap_localizations.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localized_locales/flutter_localized_locales.dart';

import 'package:flow/ui/planner/theme/planner_palettes.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:window_manager/window_manager.dart';

// flutter_rust_bridge generated bindings (Rust core, scope B).
import 'rust/frb_generated.dart';
import 'rust/rust_api.dart';

import 'cubits/settings.dart';
import 'pages/events/page.dart';
import 'pages/calendar/page.dart';
import 'pages/skola24/schedule.dart';
import 'plugin_registration.dart';
import 'package:flow/ui/planner/shell/planner_destination.dart';
import 'package:flow/ui/planner/shell/planner_navigation_shell.dart';
import 'package:flow/ui/planner/screens/planner_daily_hub_screen.dart';
import 'package:flow/ui/planner/screens/planner_focus_screen.dart';
import 'pages/onboarding/onboarding_page.dart';

import 'pages/gtc/tests.dart';
import 'pages/food/page.dart';
import 'setup.dart'
    if (dart.library.js_interop) 'setup_web.dart'
    if (dart.library.io) 'setup_io.dart';

String? dataPath;

// The Planner colour tokens are published by a Planner-owned inherited widget,
// because the theme this app builds comes from `material_ui`, whose
// `ThemeExtension` is a fork of Flutter's and cannot carry a token set that
// extends Flutter's `ThemeExtension`. The brightness is resolved here, from
// the mode the user picked and the mode the platform is in, which is the same
// resolution `MaterialApp` makes for the theme itself.
Widget _plannerTokensFor(
  BuildContext context,
  Widget? child,
  ThemeMode mode,
  String design,
  FlowCustomColors? customColors,
) {
  final platform = MediaQuery.platformBrightnessOf(context);
  final brightness = switch (mode) {
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
    ThemeMode.system => platform,
  };
  // A custom design owns its colours, so it keeps the default tokens with the
  // picked primary as the accent. Every other design reads its own palette,
  // which is what makes a design change repaint the whole app.
  final isDark = brightness == Brightness.dark;
  final colors = design == kCustomDesign && customColors != null
      ? plannerSurfaces(brightness: brightness).copyWith(
          accent: customColors.primary,
        )
      : isDark
      ? plannerPaletteFor(design).dark()
      : plannerPaletteFor(design).light();
  return PlannerTheme(
    colors: colors,
    child: child ?? Container(),
  );
}

Future<void> main(List<String> args) async {
  // Error reporting is installed before anything else can fail. A crash this
  // early used to leave no trace: the process stayed alive with a hidden
  // window and an empty log, which reads as "the app refuses to open".
  _installErrorReporting();

  setupAPI();

  // Rust core (flutter_rust_bridge, scope B of the Planner plan). The native
  // library ships inside the app on Windows and Android; initializing here
  // proves the FFI roundtrip on every debug start and makes the bridge ready
  // for the ports that follow (quick input, sync parsing).
  //
  // A package that ships without the native library must not take the whole
  // application down here. The failure is logged and startup continues, so
  // the window opens and local data stays reachable. Every later call into
  // the bridge then fails on its own and is logged by the error reporting
  // installed above. (If the library is ever missing from a package again,
  // this is the line that explains why in %TEMP%\Flow-error.log.)
  try {
    await FlowCore.init();
    if (kDebugMode) {
      // M1 toolchain proof: a hello-world call through FFI on every debug start.
      // ignore: avoid_print
      print('flow_core roundtrip: ${await helloWorld()}');
    }
  } catch (error, stackTrace) {
    _appendErrorLog('The Rust core could not start: $error', stackTrace);
  }

  // Before anything reads preferences, because `SharedPreferences` answers on
  // Windows only when this app registers its implementation itself. A Dart-only
  // plugin has no native library for Flutter's generated C++ registrant to
  // hook, so without this call the first `SharedPreferences.getInstance()`
  // below throws and the application is never started: a blank window with
  // nothing to explain it.
  registerPlatformPlugins();

  try {
    await startApp(args);
  } catch (error, stackTrace) {
    // Anything that fails before the first frame must still leave a line in
    // the log, because a release build otherwise dies with a hidden window
    // and no explanation at all.
    _appendErrorLog(error, stackTrace);
    rethrow;
  }
}

/// Everything that was in `main` before the registration call.
///
  // A separate function rather than a call in `main`, because Flutter's own
  // `runApp` is imported here and a local one would shadow it.
Future<void> startApp(List<String> args) async {

  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  usePathUrlStrategy();
  final argParser = ArgParser();
  argParser.addOption('path', abbr: 'p');
  final result = argParser.parse(args);
  dataPath = result['path'];

  final prefs = await SharedPreferences.getInstance();
  final settingsCubit = SettingsCubit(prefs);

  // The opt-in wipe: when the user asked for it and the app just updated,
  // local data goes away so the app starts from zero. The flag and the stored
  // version are read before anything else can reset or delete them.
  final packageVersion = await _packageVersion();
  final lastVersion = prefs.getString('lastSeenVersion');
  if ((prefs.getBool('eraseOnUpdate') ?? false) &&
      lastVersion != null &&
      lastVersion != packageVersion) {
    await _eraseLocalData(prefs);
  }
  await prefs.setString('lastSeenVersion', packageVersion);
  final alarmCubit = AlarmCubit(prefs);
  final taskCubit = TaskCubit(prefs);

  final sourcesService = SourcesService(settingsCubit);
  await sourcesService.setup();

  final gtcService = GtcService(
    sourcesService.local,
    client: createGtcClient(),
  );
  final gtcCubit = GtcCubit(settingsCubit, gtcService, alarmCubit: alarmCubit);
  final skola24Service = Skola24Service(
    sourcesService.local,
    client: createSkola24Client(),
  );
  final skola24Cubit = Skola24Cubit(
    settingsCubit,
    skola24Service,
    alarmCubit: alarmCubit,
  );
  try {
    await initializeGtcBackgroundSync();
  } catch (error) {
    debugPrint('GTC background scheduling could not be initialized: $error');
  }
  try {
    await initializeSkola24BackgroundSync();
  } catch (error) {
    debugPrint(
      'Skola24 background scheduling could not be initialized: $error',
    );
  }
  unawaited(gtcCubit.initialize());
  unawaited(skola24Cubit.initialize());

  await setup(settingsCubit, sourcesService, alarmCubit);

  // The home-screen widgets draw whatever the snapshot holds, so the snapshot
  // is rebuilt whenever any cubit they read from changes, including the one
  // holding the user's own calendar. One build serves every placed widget.
  // The widgets also show the user's own calendar, so this cubit has to
  // republish them too. Four other cubits do; this one was created inside the
  // provider tree instead, where no listener could reach it, so adding or
  // editing an event left the widget showing the previous one.
  final flowCubit = FlowCubit(sourcesService);
  final widgetSync = WidgetSync();
  final widgetBuilder = WidgetSnapshotBuilder(
    database: sourcesService.local,
    alarmCubit: alarmCubit,
    gtcCubit: gtcCubit,
    skola24Cubit: skola24Cubit,
    taskCubit: taskCubit,
  );
  unawaited(_republishWidgets(widgetSync, widgetBuilder));
  alarmCubit.stream.listen(
    (_) => unawaited(_republishWidgets(widgetSync, widgetBuilder)),
  );
  gtcCubit.stream.listen(
    (_) => unawaited(_republishWidgets(widgetSync, widgetBuilder)),
  );
  skola24Cubit.stream.listen(
    (_) => unawaited(_republishWidgets(widgetSync, widgetBuilder)),
  );
  taskCubit.stream.listen(
    (_) => unawaited(_republishWidgets(widgetSync, widgetBuilder)),
  );
  flowCubit.stream.listen(
    (_) => unawaited(_republishWidgets(widgetSync, widgetBuilder)),
  );

  FlutterNativeSplash.remove();
  // Error reporting was already installed at the top of `main`, so a crash
  // anywhere in startup leaves its line in the log.
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: settingsCubit),
        BlocProvider.value(value: alarmCubit),
        BlocProvider.value(value: taskCubit),
        BlocProvider<GtcCubit>(create: (_) => gtcCubit, lazy: false),
        BlocProvider<Skola24Cubit>(create: (_) => skola24Cubit, lazy: false),
        BlocProvider<SchoolYearCubit>(
          create: (context) => SchoolYearCubit(
            context.read<SourcesService>(),
            context.read<Skola24Cubit>(),
          ),
          lazy: true,
        ),
      ],
      child: Provider<SharedPreferences>.value(
        value: prefs,
        child: RepositoryProvider.value(
        value: sourcesService,
        child: BlocProvider.value(
          value: flowCubit,
          child: FlowApp(),
        ),
      ),
      ),
    ),
  );
}

/// Rebuilds and publishes the widget snapshot.
///
/// The cubits emit often, so this is deliberately cheap to call: the write is
/// serialised inside [WidgetSync] and a failure to write is not worth taking
/// the application down, because a widget showing stale data is better than one
/// that crashes it.
Future<void> _republishWidgets(
  WidgetSync widgetSync,
  WidgetSnapshotBuilder widgetBuilder,
) async {
  try {
    await widgetSync.publish(await widgetBuilder.build(now: DateTime.now()));
  } catch (error) {
    debugPrint('The widget snapshot could not be built: $error');
  }
}

/// The app's router, for tests that need to drive the real redirect rules.
///
/// The first-run redirect is the only thing that decides whether onboarding is
/// seen, so it is worth exercising through the router the app actually uses
/// rather than through a copy of the rules in a test.
@visibleForTesting
GoRouter get appRouter => _router;

/// Which navigation shell draws the routed screen.
///
/// The Planner shell is the new one and the old `FlowRootNavigation` stays behind
/// a build flag, so a build that has not opted in is unchanged. The flag is a
/// compile-time constant rather than a setting, because a setting would need a
/// new localisation string and a new key in three files for a change that no
/// user asks for twice.
///
/// The Planner shell shows every destination the router has, so no route becomes
/// unreachable by moving to it.
bool get usePlannerShell => bool.fromEnvironment(
  'PLANNER_SHELL',
  defaultValue: true,
);

Widget _shellFor(BuildContext context, Widget child) => usePlannerShell
    ? PlannerNavigationShell(
        // Every destination, not the defaults, because the app routes to events
        // and tests as well as the four the rail starts with.
        destinations: PlannerDestinationRegistry.all,
        child: UpdateCheckGate(child: child),
      )
    : FlowRootNavigation(child: UpdateCheckGate(child: child));final GoRouter _router = GoRouter(
  redirect: (context, state) {
    // The first-run setup owns the whole screen until it is finished.
    final settings = context.read<SettingsCubit>().state;

    final onboarding = state.matchedLocation == '/onboarding';
    // The guide can also be opened deliberately from Settings after setup is
    // done, so only an unattended visit is redirected away.
    if (!settings.onboardingCompleted && !onboarding) return '/onboarding';
    if (settings.onboardingCompleted &&
        onboarding &&
        state.uri.queryParameters['source'] != 'settings') {
      return '/';
    }
    return null;
  },
  routes: <RouteBase>[
    GoRoute(
      path: '/focus',
      builder: (context, state) => const PlannerFocusScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingPage(),
    ),
    ShellRoute(
      builder: (context, state, child) => _shellFor(context, child),
      routes: [
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsPage(),
          routes: [
            for (final id in settingsTree.pages.keys)
              GoRoute(
                path: id,
                builder: (context, state) => SettingsDetailsPage(
                  id: id,
                  focusedId: state.extra is String ? state.extra as String : null,
                ),
              ),
          ],
        ),
      ],
    ),
    ShellRoute(
      // The Planner shell wraps the routed screen. The old shell stays reachable
      // because every route it served is still registered here, and the flag
      // below picks which shell draws them.
      builder: (context, state, child) => _shellFor(context, child),
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const PlannerDailyHubScreen(),
          routes: [
            GoRoute(
              path: 'calendar',
              builder: (context, state) => CalendarPage(
                filter: state.extra is CalendarFilter
                    ? state.extra as CalendarFilter
                    : const CalendarFilter(),
              ),
            ),
            GoRoute(
              path: 'events',
              builder: (context, state) => const EventsPage(),
            ),
            GoRoute(
              path: 'schedule',
              builder: (context, state) => const Skola24SchedulePage(),
            ),
            GoRoute(
              path: 'tests',
              builder: (context, state) => const GtcTestsPage(),
            ),
            GoRoute(
              path: 'food',
              builder: (context, state) => const FoodPage(),
            ),
          ],
        ),
      ],
    ),
  ],
);

class FlowApp extends StatefulWidget {
  const FlowApp({super.key});

  @override
  State<FlowApp> createState() => _FlowAppState();
}

final class _FlowAppState extends State<FlowApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<GtcCubit>().handleResume();
      context.read<Skola24Cubit>().handleResume();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return _buildApp(null, null);
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) =>
          _buildApp(lightDynamic, darkDynamic),
    );
  }

  Widget _buildApp(ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
    final virtualWindowFrameBuilder = VirtualWindowFrameInit();
    return BlocBuilder<SettingsCubit, FlowSettings>(
      buildWhen: (previous, current) =>
          previous.design != current.design ||
          previous.customPrimary != current.customPrimary ||
          previous.customAccent != current.customAccent ||
          previous.customGradient != current.customGradient ||
          previous.themeMode != current.themeMode ||
          previous.locale != current.locale ||
          previous.density != current.density ||
          previous.highContrast != current.highContrast,
      builder: (context, state) {
        // Date and time formatting without an explicit locale falls back to
        // the Intl default, which is otherwise English. Keeping it in step
        // with the chosen language means a missed format call still reads
        // correctly.
        Intl.defaultLocale = state.locale.isEmpty
            ? null
            : state.locale.replaceAll('-', '_');
        return MaterialApp.router(
          debugShowCheckedModeBanner: false,
          routerConfig: _router,
          title: applicationName,
          theme: getThemeData(
            state.design,
            false,
            state.density.toFlutter(),
            lightDynamic,
            state.highContrast,
            customColorsFromSettings(state.customPrimary, state.customAccent),
            state.customGradient,
          ),
          darkTheme: getThemeData(
            state.design,
            true,
            state.density.toFlutter(),
            darkDynamic,
            state.highContrast,
            customColorsFromSettings(state.customPrimary, state.customAccent),
            state.customGradient,
          ),
          themeMode: state.themeMode,
          // An empty locale means "follow the device language"; MaterialApp
          // then picks the supported locale that best matches. Substituting
          // the app's own default here made "System default" resolve to
          // Swedish on every device, whatever its language.
          locale: state.locale.isEmpty ? null : Locale(state.locale),
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            LeapLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            LocaleNamesLocalizationsDelegate(),
          ],
          builder: (context, child) {
            if (!state.nativeTitleBar) {
              child = virtualWindowFrameBuilder(context, child);
            }
            return _plannerTokensFor(
              context,
              child,
              state.themeMode,
              state.design,
              customColorsFromSettings(
                state.customPrimary,
                state.customAccent,
              ),
            );
          },
          supportedLocales: AppLocalizations.supportedLocales,
        );
      },
    );
  }
}

const flavor = appFlavor ?? String.fromEnvironment('flavor');
const isNightly =
    flavor == 'nightly' || flavor == 'dev' || flavor == 'development';
const shortApplicationName = isNightly ? 'Flow Nightly' : 'Flow';
const applicationName = shortApplicationName;

Future<String> getCurrentVersion() async {
  const envVersion = String.fromEnvironment('version');
  if (envVersion.isNotEmpty) return envVersion;
  final info = await PackageInfo.fromPlatform();
  return info.version;
}

/// Sends uncaught framework errors to a log file, and replaces the grey error
/// box of a release build with a dark card that names the cause. A grey box
/// hides the reason and reads as a broken theme; the card and the log do not.
void _installErrorReporting() {
  PlatformDispatcher.instance.onError = (error, stack) {
    _appendErrorLog(error, stack);
    return true;
  };
  FlutterError.onError = (details) {
    _appendErrorLog(details.exception, details.stack ?? StackTrace.current);
  };
  ErrorWidget.builder = (details) => _ErrorCard(details: details);
}

void _appendErrorLog(Object error, StackTrace stack) {
  try {
    final line = '''${DateTime.now().toIso8601String()}  $error
$stack

''';
    final file = File('${Directory.systemTemp.path}${Platform.pathSeparator}Flow-error.log');
    file.writeAsStringSync(line, mode: FileMode.append);
  } catch (_) {
    // A log that cannot be written must never take the app down.
  }
}

/// The dark card a failed build draws instead of the grey error box.
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.details});

  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final localizations = AppLocalizations.of(context);
    return Material(
      color: colors.canvas,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: colors.textMuted, size: 32),
              const SizedBox(height: 12),
              Text(
                details.exceptionAsString(),
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.text),
              ),
              const SizedBox(height: 8),
              Text(
                localizations.errorCardHint,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The version the running build reports, as `version+build`.
Future<String> _packageVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return '${info.version}+${info.buildNumber}';
  } catch (_) {
    return 'unknown';
  }
}

/// Removes the local database and every preference except the two keys this
/// wipe itself keeps: the flag and the stored version.
///
/// The local database is `local.db` (the service opens it under the name
/// `local`), so that is the file removed here. `flow.db` and the journal
/// side files are removed too, because older builds and an interrupted
/// write can leave them behind.
Future<void> _eraseLocalData(SharedPreferences prefs) async {
  try {
    final dir = await getFlowDirectory();
    for (final name in ['local.db', 'flow.db']) {
      for (final suffix in ['', '-wal', '-shm']) {
        final file = File('$dir/$name$suffix');
        if (file.existsSync()) file.deleteSync();
      }
    }
  } catch (_) {
    // A file that cannot be removed must not take the app down; the
    // preferences are cleared below regardless.
  }
  for (final key in prefs.getKeys().toList()) {
    if (key == 'eraseOnUpdate' || key == 'lastSeenVersion') continue;
    await prefs.remove(key);
  }
}
