/// The Daily Hub: the screen the app opens on.
///
/// The hub is the landing experience, so it is one screen that answers what
/// the day holds. It reads the cubits and the services, builds the value the
/// hub widgets draw, and hands every change back through a write path that
/// already exists.
library;

import 'dart:async';

import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/flow.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow_api/models/note/model.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/planner_flow_reader.dart';
import '../data/planner_hub_data.dart';
import '../quick_add/planner_quick_add.dart';
import '../quick_add/planner_quick_add_writer.dart';
import '../quick_add/planner_quick_input.dart';
import '../shell/planner_hub_module.dart';
import '../state/planner_hub_customization_store.dart';
import '../theme/planner_labels.dart';
import 'planner_day_hub.dart';
import 'planner_hub_customize_dialog.dart';

/// The Planner Daily Hub, wired to the app own state.
class PlannerDailyHubScreen extends StatefulWidget {
  const PlannerDailyHubScreen({super.key});

  @override
  State<PlannerDailyHubScreen> createState() => _PlannerDailyHubScreenState();
}

class _PlannerDailyHubScreenState extends State<PlannerDailyHubScreen> {
  DateTime _day = DateTime.now();
  late Future<PlannerFlowDay> _read;
  PlannerHubCustomization _customization = const PlannerHubCustomization();
  PlannerHubCustomizationStore? _store;

  @override
  void initState() {
    super.initState();
    _read = _readDay();
    // The customization is a preference, and a preference is read
    // asynchronously, so the hub starts on the default order and the user's
    // order follows as soon as it arrives.
    unawaited(_loadStore());
  }

  Future<void> _loadStore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final store = PlannerHubCustomizationStore(prefs);
    setState(() {
      _store = store;
      _customization = store.read();
    });
  }

  Future<PlannerFlowDay> _readDay() =>
      PlannerFlowReader(context.read<FlowCubit>()).readDay(_day);

  /// Reloads what the day holds after a change.
  void _refresh() => setState(() => _read = _readDay());

  void _shiftDay(int days) => setState(() {
    _day = DateTime(_day.year, _day.month, _day.day + days);
    _read = _readDay();
  });

  Future<void> _customizeHub() async {
    final localizations = AppLocalizations.of(context);
    final result = await showPlannerHubCustomizeDialog(
      context,
      current: _customization,
      titles: _titles(localizations),
      title: _labels().customizeHub,
    );
    if (result == null) return;
    setState(() => _customization = result);
    await _store?.write(result);
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return FlowNavigation(
      title: localizations.dashboard,
      actions: <Widget>[
        IconButton(
          icon: const Icon(Icons.center_focus_weak),
          tooltip: localizations.focusView,
          onPressed: () => context.push('/focus'),
        ),
        IconButton(
          icon: const PhosphorIcon(PhosphorIconsLight.caretLeft),
          tooltip: localizations.previousWeek,
          onPressed: () => _shiftDay(-1),
        ),
        IconButton(
          icon: const PhosphorIcon(PhosphorIconsLight.caretRight),
          tooltip: localizations.nextWeek,
          onPressed: () => _shiftDay(1),
        ),
      ],
      body: _body(),
    );
  }

  /// The hub body, and the localizations its Flutter widgets need.
  ///
  /// The app builds its theme through material_ui, whose localizations are a
  /// fork of Flutter's, so a Flutter widget such as the note field cannot read
  /// MaterialLocalizations from the tree the app provides. The override brings
  /// Flutter's own delegate to this subtree only, so an English fallback never
  /// leaks into the rest of the app.
  Widget _body() => Localizations(
    locale: const Locale('en'),
    delegates: const [
      DefaultWidgetsLocalizations.delegate,
      DefaultMaterialLocalizations.delegate,
    ],
    child: Column(
      children: [
        PlannerQuickInput(
          hint: AppLocalizations.of(context).titleHint,
        ),
        Expanded(
          child: FutureBuilder<PlannerFlowDay>(
            future: _read,
            builder: (context, snapshot) {
              final day = snapshot.data ?? const PlannerFlowDay();
              return _content(day);
            },
          ),
        ),
      ],
    ),
  );

  /// The BlocBuilder chain that rebuilds the hub when a cubit changes.
  Widget _content(PlannerFlowDay day) =>
      BlocBuilder<TaskCubit, List<SchoolTask>>(
        builder: (context, tasks) =>
            BlocBuilder<Skola24Cubit, Skola24State>(
              builder: (context, skola24) =>
                  BlocBuilder<GtcCubit, GtcState>(
                    builder: (context, gtc) =>
                        BlocBuilder<AlarmCubit, AlarmState>(
                          builder: (context, alarms) => _hub(
                            tasks: tasks,
                            skola24: skola24,
                            gtc: gtc,
                            alarms: alarms,
                            day: day,
                          ),
                        ),
                  ),
            ),
      );

  /// The day hub itself.
  Widget _hub({
    required List<SchoolTask> tasks,
    required Skola24State skola24,
    required GtcState gtc,
    required AlarmState alarms,
    required PlannerFlowDay day,
  }) {
    final localizations = AppLocalizations.of(context);
    final data = PlannerHubBuilder(
      day: _day,
      tasks: tasks,
      flow: day,
      reminders: _reminders(alarms),
      lessons: _lessons(skola24),
      tests: _tests(gtc),
    ).build();
    return PlannerDayHub(
      data: data,
      titles: _titles(localizations),
      customization: _customization,
      labels: _labels(),
      greeting: _greeting(),
      dateLabel: _dateLabel(_day),
      emptyTasksLabel: localizations.noTasksToday,
      emptyTimelineLabel: localizations.nothingScheduled,
      emptyUpcomingLabel: localizations.noEvents,
      notesHint: localizations.note,
      overviewEmptyLabel: localizations.noTasksToday,
      overviewDoneLabel: localizations.nothingScheduled,
      onToggleTask: (task) => context.read<TaskCubit>().toggleTask(task.id),
      onAddTask: () => _openQuickAdd(PlannerQuickAddKind.task),
      onAddNote: () => _openQuickAdd(PlannerQuickAddKind.note),
      onKeepNote: _keepNote,
      onCustomize: _customizeHub,
      onReorderModule: _reorderModule,
      onResizeModule: _resizeModule,
    );
  }



  /// Moves a module onto the slot the user dropped it on.
  void _reorderModule(PlannerHubModule from, int to) {
    setState(() => _customization = _customization.withReordered(from, to));
    unawaited(_store?.write(_customization));
  }

  /// Swaps a module between one column and the whole row.
  void _resizeModule(PlannerHubModule module) {
    final next =
        _customization.sizeOf(module) == PlannerHubModuleSize.wide
        ? PlannerHubModuleSize.normal
        : PlannerHubModuleSize.wide;
    setState(() => _customization = _customization.withSize(module, next));
    unawaited(_store?.write(_customization));
  }

  List<PlannerHubReminder> _reminders(AlarmState state) => <PlannerHubReminder>[
    for (final alarm in state.alarms)
      if (_isSameDay(alarm.date, _day))
        PlannerHubReminder(start: alarm.date, title: alarm.title),
  ];

  List<PlannerHubLesson> _lessons(Skola24State state) => <PlannerHubLesson>[
    for (final day in state.scheduleDays)
      if (_isSameDay(day.date, _day))
        for (final lesson in day.lessons)
          PlannerHubLesson(
            start: lesson.start,
            title: lesson.name,
            location: lesson.location,
          ),
  ];

  List<PlannerHubTest> _tests(GtcState state) => <PlannerHubTest>[
    for (final day in state.testDays)
      if (_isSameDay(day.date, _day))
        for (final test in day.tests)
          PlannerHubTest(start: test.date, title: test.name),
  ];

  static bool _isSameDay(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  /// Opens the quick-add sheet, and writes what it collects.
  Future<void> _openQuickAdd(PlannerQuickAddKind kind) async {
    final draft = await showPlannerQuickAddSheet(
      context,
      initialKind: kind,
      labels: _labels(),
    );
    if (draft == null) return;
    await _write(draft);
  }

  Future<void> _write(PlannerQuickAddDraft draft) async {
    final writer = PlannerQuickAddWriter(
      flow: context.read<FlowCubit>(),
      tasks: context.read<TaskCubit>(),
    );
    final result = await writer.write(draft);
    if (!mounted) return;
    if (result is PlannerWriteFailed) {
      final localizations = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizations.saveFailed)),
      );
      return;
    }
    _refresh();
  }

  /// Writes a note the user typed straight on the hub.
  Future<void> _keepNote(String text) async {
    final title = text.trim();
    for (final source in context.read<FlowCubit>().getCurrentServices()) {
      final note = source.note;
      if (note == null || !note.isEditable) continue;
      await note.createNote(Note(name: title));
      if (!mounted) return;
      _refresh();
      return;
    }
    if (!mounted) return;
    final localizations = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(localizations.saveFailed)),
    );
  }

  static String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  static String _dateLabel(DateTime day) => DateFormat.yMMMMd().format(day);

  Map<PlannerHubModule, String> _titles(AppLocalizations l) =>
      <PlannerHubModule, String>{
        PlannerHubModule.overview: l.dashboard,
        PlannerHubModule.tasks: l.tasks,
        PlannerHubModule.timeline: l.calendar,
        PlannerHubModule.notes: l.notes,
        PlannerHubModule.progress: l.moduleProgress,
        PlannerHubModule.heatmap: l.moduleHeatmap,
        PlannerHubModule.connections: _labels().sectionPeople,
      };

  /// The strings the hub draws, in the language the user picked.
  ///
  /// Every value comes from the app own localisation, so the hub needs no
  /// translation of its own and a language added to the app covers it.
  PlannerLabels _labels() {
    final l = AppLocalizations.of(context);
    return PlannerLabels(
      customizeHub: l.customizeHub,
      add: l.create,
      expand: l.expand,
      collapse: l.collapse,
      keep: l.keep,
      hidden: l.hidden,
      moveUp: l.moveUp,
      moveDown: l.moveDown,
      reset: l.reset,
      save: l.save,
      synced: l.synced,
      emptyTasks: l.noOpenTasks,
      emptyTimeline: l.nothingScheduled,
      emptyUpcoming: l.nothingComingUp,
      notesHint: l.writeNote,
      sectionNotes: l.notes,
      noNotes: l.noNotes,
      sectionSubtasks: l.subtasks,
      noSubtasks: l.noSubtasks,
      sectionRecurrence: l.recurrence,
      noRecurrence: l.doesNotRepeat,
      sectionSource: l.source,
      noSource: l.thisDeviceOnly,
      sectionPeople: l.people,
      noPeople: l.noPeopleLinked,
      sectionPlaces: l.places,
      noPlaces: l.noPlacesLinked,
      close: l.close,
      task: l.task,
      event: l.event,
      note: l.note,
      titleHint: l.titleHint,
      date: l.date,
      group: l.group,
      place: l.place,
      person: l.person,
      notes: l.notes,
      cancel: l.cancel,
    );
  }
}
