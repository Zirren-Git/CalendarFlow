import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/pages/skola24/schedule.dart';
import 'package:flow/pages/skola24/schedule_grid.dart';
import 'package:flow/pages/skola24/skola24_filter_controls.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_skola24/flow_skola24.dart' as skola24;
import 'package:material_leap/material_leap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common/sqlite_api.dart';

/// A Monday, because the body is handed the Monday of the week it shows.
final _monday = DateTime(2026, 11, 23);

/// One lesson an hour from early morning to late afternoon, so the grid is
/// taller than the screen and can actually be scrolled.
List<Skola24ScheduleLesson> _weekLessons() => <Skola24ScheduleLesson>[
  for (var hour = 6; hour < 20; hour++)
    Skola24ScheduleLesson(
      lessonGuid: 'lesson-$hour',
      upstreamId: 'lesson-$hour@mon',
      name: 'Lektion $hour',
      description: 'Larare',
      location: 'T13',
      start: DateTime(_monday.year, _monday.month, _monday.day, hour),
      end: DateTime(_monday.year, _monday.month, _monday.day, hour + 1),
    ),
];

/// The days as the cubit would have grouped them, which is what the body draws.
List<Skola24ScheduleDay> _weekDays() => <Skola24ScheduleDay>[
  Skola24ScheduleDay(date: _monday, lessons: _weekLessons()),
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
    'skola24PersonId': 'Test Person',
  }));

  testWidgets('opening the filter keeps the grid where it was scrolled', (
    tester,
  ) async {
    // The window buttons of the app bar ask the window manager about three
    // window states. Nothing is running the plugin here, so the channel answers
    // that none of them holds.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          (MethodCall call) async => false,
        );

    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsCubit(prefs);
    addTearDown(settings.close);
    // The service is never called: the body only reads the cubit to know
    // whether a class or a person is selected, and the days are handed in.
    final skola = Skola24Cubit(
      settings,
      Skola24Service(DatabaseService(_noDatabase), client: _NoUpstream()),
    );
    addTearDown(skola.close);

    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      _ScheduleTab(
        settings: settings,
        skola: skola,
        scrollController: scrollController,
      ),
    );
    await _settle(tester);

    // The grid has to be scrollable first, or there is nothing to check.
    await tester.drag(find.byType(WeekTimetable).first, const Offset(0, -400));
    await _settle(tester);
    final scrolled = scrollController.offset;
    expect(
      scrolled,
      greaterThan(100),
      reason: 'the grid did not scroll, so the test cannot check anything',
    );

    // Open the filter panel, which is what used to reset the grid. The tap is
    // the user's own action on the tab's filter button, which toggles a
    // conditional child of the grid's `Column` through `setState` — and, under
    // the hood, rebuilds the whole tab through the navigation that hosts it.
    await tester.tap(find.byType(FloatingActionButton));
    await _settle(tester);
    expect(find.byType(Skola24FilterControls), findsOne);
    expect(
      scrollController.offset,
      closeTo(scrolled, 1),
      reason: 'the grid jumped back to the top when the filter opened',
    );

    // Close it again, which must not move it either.
    await tester.tap(find.byType(FloatingActionButton));
    await _settle(tester);
    expect(find.byType(Skola24FilterControls), findsNothing);
    expect(
      scrollController.offset,
      closeTo(scrolled, 1),
      reason: 'the grid jumped back to the top when the filter closed',
    );
  });
}

/// The schedule tab as the app actually builds it.
///
/// The filter panel is passed to the body exactly as the page passes it: absent,
/// or present in the first slot of the body's `Column`. What matters here is
/// that the body sits under the page's own [FlowNavigation], which is what the
/// page rebuilds when its filter button is tapped.
class _ScheduleTab extends StatefulWidget {
  const _ScheduleTab({
    required this.settings,
    required this.skola,
    required this.scrollController,
  });

  final SettingsCubit settings;
  final Skola24Cubit skola;
  final ScrollController scrollController;

  @override
  State<_ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<_ScheduleTab> {
  bool _filterOpen = false;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: widget.settings),
      BlocProvider.value(value: widget.skola),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        GlobalMaterialLocalizations.delegate,
        LeapLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: FlowNavigation(
        title: 'Schema',
        floatingActionButton: FloatingActionButton(
          heroTag: 'filter',
          onPressed: () => setState(() => _filterOpen = !_filterOpen),
          child: const PhosphorIcon(PhosphorIconsLight.funnel),
        ),
        body: Skola24ScheduleBody(
          state: Skola24State(
            enabled: true,
            classCode: '',
            personId: 'Test Person',
            intervalMinutes: 15,
            weeksAhead: 1,
            weeksBehind: 1,
            scheduleDays: _weekDays(),
            scheduleLoading: false,
            scheduleLoadedAt: DateTime(_monday.year, _monday.month, _monday.day),
          ),
          days: _weekDays(),
          weekStart: _monday,
          onWeekChanged: (_) {},
          hiddenLessonGuids: const {},
          preferredLessonGuids: const {},
          scrollController: widget.scrollController,
          filterControls: _filterOpen ? _filterControls() : null,
        ),
      ),
    ),
  );
}

Widget _filterControls() => Skola24FilterControls(
  subjectController: TextEditingController(),
  teacherController: TextEditingController(),
  roomController: TextEditingController(),
  presets: const [],
  activePresetId: null,
  onChanged: () {},
  onSave: () {},
  onApply: (_) {},
  onDelete: (_) {},
  onClear: () {},
);

/// Pumps until the body stops scheduling frames.
///
/// [pumpAndSettle] waits for *zero* pending frames, and something in this page
/// keeps one scheduled, so it never returns. This stops after a bounded number
/// of frames instead, which is enough for the layout, the filter panel and the
/// scroll position to settle.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20 && tester.binding.hasScheduledFrame; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// A database factory that is never called: the cubit is constructed but no
/// schedule is ever loaded from it.
Future<Database> _noDatabase({
  String name = '',
  int? version,
  dynamic onUpgrade,
  dynamic onCreate,
}) => throw StateError('the schedule body does not touch the database');

/// An upstream that is never called: the cubit is constructed but the days are
/// handed straight to the body.
final class _NoUpstream implements skola24.Skola24ScheduleClient {
  @override
  bool get resolvesSchoolConfiguration => false;

  @override
  Future<String> fetchScope(String host, String schoolName) async =>
      throw StateError('the schedule body does not fetch a schedule');

  @override
  Future<List<skola24.Skola24School>> fetchUnits(
    String scope,
    String host,
  ) async => throw StateError('the schedule body does not fetch units');

  @override
  Future<List<skola24.Skola24SchoolYear>> fetchSchoolYears(
    String scope,
    String host,
  ) async => throw StateError('the schedule body does not fetch school years');

  @override
  Future<List<skola24.Skola24Class>> fetchClasses(
    String scope,
    String host,
    String unitGuid,
  ) async => throw StateError('the schedule body does not fetch classes');

  @override
  Future<String> fetchPersonSignature(String scope, String id) async =>
      throw StateError('the schedule body does not fetch a signature');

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
  }) async => throw StateError('the schedule body does not fetch lessons');
}