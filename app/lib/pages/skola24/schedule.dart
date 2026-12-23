import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/models/skola24_filter.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../widgets/paging/error.dart';
import 'lesson_dialog.dart';
import 'schedule_grid.dart';
import 'skola24_filter_controls.dart';

/// The Skola24 timetable, laid out as a week grid.
///
/// The layout follows the school's own view: the days of the week across the
/// top, the times of day down the side, and each lesson placed in the day and
/// at the hour it happens. The colours come from the timetable, the surfaces
/// and type from the app's own theme.
class Skola24SchedulePage extends StatefulWidget {
  const Skola24SchedulePage({super.key});

  @override
  State<Skola24SchedulePage> createState() => _Skola24SchedulePageState();
}

final class _Skola24SchedulePageState extends State<Skola24SchedulePage> {
  /// Monday of the week currently shown.
  late DateTime _weekStart;

  /// Holds where the grid is scrolled to.
  ///
  /// Hiding or showing a lesson changes the settings, which rebuilds this page
  /// from the shell down. A controller owned here keeps the grid at the offset
  /// the user left it at instead of jumping back to the top.
  final ScrollController _scheduleScrollController = ScrollController();

  /// Current subject, teacher and room filters. Empty means “show everything”.
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _teacherController = TextEditingController();
  final TextEditingController _roomController = TextEditingController();

  /// Whether the filter panel is open.
  bool _filterOpen = false;

  /// The saved filter currently applied, or null when typing a manual filter.
  String? _activePresetId;

  @override
  void initState() {
    super.initState();
    _weekStart = _mondayOf(DateTime.now());
    Future.microtask(() {
      if (!mounted) return;
      context.read<Skola24Cubit>().loadSchedule();
    });
  }

  @override
  void dispose() {
    _scheduleScrollController.dispose();
    _subjectController.dispose();
    _teacherController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return BlocBuilder<SettingsCubit, FlowSettings>(
      builder: (settingsContext, settings) {
        final hidden = settings.skola24HiddenLessons.toSet();
        final preferred = settings.skola24PreferredLessons.toSet();
        final presets = Skola24FilterPreset.decodeList(
          settings.skola24SavedFilters,
        );
        return BlocBuilder<Skola24Cubit, Skola24State>(
          builder: (context, state) => FlowNavigation(
            title: localization.skola24ScheduleTitle,
            actions: [
              if (hidden.isNotEmpty)
                IconButton(
                  icon: const PhosphorIcon(PhosphorIconsLight.eyeSlash),
                  tooltip: localization.skola24HiddenLessons(hidden.length),
                  onPressed: () => _showHiddenLessons(settingsContext, state),
                ),
              IconButton(
                icon: const PhosphorIcon(PhosphorIconsLight.funnel),
                tooltip: localization.filter,
                onPressed: () => setState(() => _filterOpen = !_filterOpen),
              ),
              IconButton(
                icon: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
                tooltip: localization.skola24ScheduleRefresh,
                onPressed: state.scheduleLoading
                    ? null
                    : () => context.read<Skola24Cubit>().loadSchedule(
                        force: true,
                      ),
              ),
            ],
            body: Skola24ScheduleBody(
              state: state,
              days: _filteredDays(state.scheduleDays),
              weekStart: _weekStart,
              onWeekChanged: (week) => setState(() => _weekStart = week),
              hiddenLessonGuids: hidden,
              preferredLessonGuids: preferred,
              scrollController: _scheduleScrollController,
              filterControls: _filterOpen
                  ? Skola24FilterControls(
                      subjectController: _subjectController,
                      teacherController: _teacherController,
                      roomController: _roomController,
                      presets: presets,
                      activePresetId: _activePresetId,
                      onChanged: () => setState(() => _activePresetId = null),
                      onSave: () => _saveFilter(settingsContext, presets),
                      onApply: _applyFilter,
                      onDelete: (preset) => settingsContext
                          .read<SettingsCubit>()
                          .changeSkola24SavedFilters([
                            for (final entry
                                in settings.skola24SavedFilters.where(
                                  (entry) =>
                                      entry !=
                                      Skola24FilterPreset.encode(preset),
                                ))
                              entry,
                          ]),
                      onClear: () => setState(() {
                        _subjectController.clear();
                        _teacherController.clear();
                        _roomController.clear();
                        _activePresetId = null;
                      }),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }

  /// Removes lessons that do not match the current subject, teacher or room.
  List<Skola24ScheduleDay> _filteredDays(List<Skola24ScheduleDay> days) {
    final subject = _subjectController.text.trim().toLowerCase();
    final teacher = _teacherController.text.trim().toLowerCase();
    final room = _roomController.text.trim().toLowerCase();
    if (subject.isEmpty && teacher.isEmpty && room.isEmpty) return days;
    return [
      for (final day in days)
        Skola24ScheduleDay(
          date: day.date,
          lessons: day.lessons
              .where((lesson) {
                final name = lesson.name.toLowerCase();
                final descriptionLines = lesson.description
                    .split('\n')
                    .map((line) => line.trim())
                    .where((line) => line.isNotEmpty)
                    .toList(growable: false);
                final lessonTeacher =
                    (descriptionLines.isEmpty ? '' : descriptionLines.first)
                        .toLowerCase();
                final location = lesson.location.toLowerCase();
                if (subject.isNotEmpty && !name.contains(subject)) return false;
                if (teacher.isNotEmpty && !lessonTeacher.contains(teacher)) {
                  return false;
                }
                if (room.isNotEmpty && !location.contains(room)) return false;
                return true;
              })
              .toList(growable: false),
        ),
    ];
  }

  void _applyFilter(Skola24FilterPreset preset) {
    setState(() {
      _subjectController.text = preset.subject;
      _teacherController.text = preset.teacher;
      _roomController.text = preset.room;
      _activePresetId = preset.id;
    });
  }

  Future<void> _saveFilter(
    BuildContext context,
    List<Skola24FilterPreset> presets,
  ) async {
    final localizations = AppLocalizations.of(context);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => ResponsiveAlertDialog(
        title: Text(localizations.saveFilter),
        content: TextFormField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: localizations.filterName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(localizations.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(localizations.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final preset = Skola24FilterPreset(
      id: 'filter-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      subject: _subjectController.text.trim(),
      teacher: _teacherController.text.trim(),
      room: _roomController.text.trim(),
    );
    if (!context.mounted) return;
    await context.read<SettingsCubit>().changeSkola24SavedFilters([
      for (final existing in presets.where(
        (existing) => existing.id != preset.id,
      ))
        Skola24FilterPreset.encode(existing),
      Skola24FilterPreset.encode(preset),
    ]);
    if (!mounted) return;
    setState(() => _activePresetId = preset.id);
  }

  /// Lists the lessons currently hidden, each with a way to show it again.
  ///
  /// A hidden lesson is out of sight everywhere in the timetable, so without
  /// this there would be no way back once the lesson itself had scrolled away.
  void _showHiddenLessons(BuildContext context, Skola24State state) {
    final localization = AppLocalizations.of(context);
    final settingsCubit = context.read<SettingsCubit>();
    final hidden = settingsCubit.state.skola24HiddenLessons.toSet();
    final shown = <String>{};
    final lessons = <Skola24ScheduleLesson>[];
    for (final day in state.scheduleDays) {
      for (final lesson in day.lessons) {
        if (!hidden.contains(lesson.lessonGuid)) continue;
        if (!shown.add(lesson.lessonGuid)) continue;
        lessons.add(lesson);
      }
    }

    showDialog<void>(
      context: context,
      builder: (context) => ResponsiveAlertDialog(
        title: Text(localization.skola24HiddenLessons(hidden.length)),
        constraints: const BoxConstraints(maxWidth: LeapBreakpoints.compact),
        content: SizedBox(
          width: double.maxFinite,
          child: lessons.isEmpty
              ? Text(
                  localization.skola24NoHiddenLessons,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: plannerColorsOf(context).textMuted,
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: lessons.length,
                  itemBuilder: (context, index) {
                    final lesson = lessons[index];
                    final colors = plannerColorsOf(context);
                    // The same stable accent the grid gives the subject, so
                    // a hidden lesson looks like the lesson it restores.
                    final accent = plannerAccentFor(lesson.name, colors);
                    return ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: plannerWash(accent, alpha: 0.18),
                          borderRadius: BorderRadius.circular(
                            plannerChipRadius,
                          ),
                        ),
                        child: Center(
                          child: PhosphorIcon(
                            PhosphorIconsLight.graduationCap,
                            color: accent,
                          ),
                        ),
                      ),
                      title: Text(
                        lesson.name.isEmpty ? '—' : lesson.name,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: colors.text,
                        ),
                      ),
                      subtitle: Text(
                        lesson.location,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      trailing: IconButton(
                        icon: const PhosphorIcon(PhosphorIconsLight.eye),
                        tooltip: localization.showLesson,
                        onPressed: () {
                          final remaining = Set<String>.of(hidden)
                            ..remove(lesson.lessonGuid);
                          settingsCubit.changeSkola24HiddenLessons(
                            remaining.toList(),
                          );
                          Navigator.of(context).pop();
                        },
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              settingsCubit.changeSkola24HiddenLessons(const []);
              Navigator.of(context).pop();
            },
            child: Text(localization.skola24ShowAll),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(localization.close),
          ),
        ],
      ),
    );
  }
}

/// The body of the schedule tab, without the app bar that hosts it.
///
/// Public because the layout it owns — a conditional filter panel in front of
/// the grid, inside one [Column] — is what the scroll position depends on, so
/// it has to be buildable without the cubits and the shell around it.
final class Skola24ScheduleBody extends StatelessWidget {
  const Skola24ScheduleBody({
    super.key,
    required this.state,
    required this.days,
    required this.weekStart,
    required this.onWeekChanged,
    required this.hiddenLessonGuids,
    required this.preferredLessonGuids,
    required this.scrollController,
    this.filterControls,
  });

  final Skola24State state;

  /// The days to draw, after the user's saved or manual filters were applied.
  final List<Skola24ScheduleDay> days;
  final DateTime weekStart;
  final ValueChanged<DateTime> onWeekChanged;

  /// Upstream ids of the lessons the user chose to hide.
  final Set<String> hiddenLessonGuids;

  /// Lessons that win when they overlap another.
  final Set<String> preferredLessonGuids;

  /// Holds where the grid is scrolled to, so it survives a rebuild.
  final ScrollController scrollController;

  /// The filter panel, when it is open.
  final Widget? filterControls;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final cubit = context.read<Skola24Cubit>();

    if (state.scheduleLoading && state.scheduleDays.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.scheduleError != null && state.scheduleDays.isEmpty) {
      return ErrorIndicatorDisplay(
        onTryAgain: () => cubit.loadSchedule(force: true),
      );
    }

    final hasSelection =
        cubit.state.classCode.isNotEmpty || cubit.state.personId.isNotEmpty;
    if (!hasSelection || days.isEmpty) {
      final colors = plannerColorsOf(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(plannerSpaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PhosphorIcon(
                PhosphorIconsLight.calendarBlank,
                size: 40,
                color: colors.textMuted,
              ),
              const SizedBox(height: plannerSpaceM),
              Text(
                hasSelection
                    ? localization.noEvents
                    : localization.skola24ScheduleNoSelection,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: colors.text,
                ),
              ),
              const SizedBox(height: plannerSpaceS),
              // What this tab shows sits under the grid once there is one, so
              // it is kept out of the way here too and left to the caller.
              Text(
                localization.skola24ScheduleInfo,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final weeks = _weeksWithLessons(days);
    final week = _weekFor(weeks, weekStart);
    if (week == null) {
      return Center(
        child: Text(
          localization.noEvents,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: plannerColorsOf(context).textMuted,
          ),
        ),
      );
    }
    final index = weeks.indexOf(week);

    return Column(
      children: [
        // Keyed, because the filter panel is a conditional child. Without a key
        // Flutter pairs the children of a rebuild by position, so opening or
        // closing the panel swapped the grid out of its slot and rebuilt it
        // from nothing — which reset the vertical scroll the holder keeps.
        if (filterControls != null)
          KeyedSubtree(
            key: const ValueKey('schedule-filter-controls'),
            child: filterControls!,
          ),
        Expanded(
          key: const ValueKey('week-timetable'),
          child: WeekTimetable(
            lessons: week.lessons,
            weekStart: week.start,
            hasPrevious: index > 0,
            hasNext: index >= 0 && index < weeks.length - 1,
            onPrevious: index <= 0
                ? null
                : () => onWeekChanged(weeks[index - 1].start),
            onNext: index < 0 || index >= weeks.length - 1
                ? null
                : () => onWeekChanged(weeks[index + 1].start),
            onToday: () => onWeekChanged(_mondayOf(DateTime.now())),
            loadedAt: state.scheduleLoadedAt,
            hiddenLessonGuids: hiddenLessonGuids,
            preferredLessonGuids: preferredLessonGuids,
            onLessonPressed: (lesson) => _openLesson(context, lesson),
            scrollController: scrollController,
            infoText: localization.skola24ScheduleDescription,
          ),
        ),
      ],
    );
  }

  /// Opens the details of [lesson], where it can be shown or hidden.
  ///
  /// A widget of its own has no build context of its own, so the one that
  /// hosts the grid is handed in with the lesson.
  void _openLesson(BuildContext context, Skola24ScheduleLesson lesson) {
    final settingsCubit = context.read<SettingsCubit>();
    // An empty choice reminds every lesson, so a lesson is "on" either because
    // it was named or because nothing has been named yet.
    final chosen = settingsCubit.state.skola24NotifiedLessons.toSet();
    // The lessons that clash with this one, which is what "Only this lesson"
    // acts on. Clashes are counted across the whole visible week rather than
    // the day alone, so the count says what the timetable really shows.
    final overlaps = [
      for (final day in days)
        for (final other in day.lessons)
          if (other.lessonGuid != lesson.lessonGuid &&
              other.start.isBefore(lesson.end) &&
              lesson.start.isBefore(other.end))
            other,
    ];
    showDialog<void>(
      context: context,
      builder: (context) => Skola24LessonDialog(
        lesson: lesson,
        isHidden: hiddenLessonGuids.contains(lesson.lessonGuid),
        isPreferred: settingsCubit.state.skola24PreferredLessons.contains(
          lesson.lessonGuid,
        ),
        isNotified: chosen.isEmpty || chosen.contains(lesson.lessonGuid),
        overlappingLessons: overlaps,
      ),
    );
  }
}

/// The Monday of the week containing [date].
DateTime _mondayOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// The weeks that contain at least one lesson, oldest first.
///
/// Only weeks with lessons are offered, because the rest are holidays and would
/// be empty pages.
List<_Week> _weeksWithLessons(List<Skola24ScheduleDay> days) {
  final byWeek = <DateTime, List<Skola24ScheduleLesson>>{};
  for (final day in days) {
    if (day.lessons.isEmpty) continue;
    byWeek
        .putIfAbsent(_mondayOf(day.date), () => <Skola24ScheduleLesson>[])
        .addAll(day.lessons);
  }
  return byWeek.entries
      .map((entry) => _Week(start: entry.key, lessons: entry.value))
      .toList()
    ..sort((a, b) => a.start.compareTo(b.start));
}

/// The week to show, preferring [preferred] when it has lessons.
_Week? _weekFor(List<_Week> weeks, DateTime preferred) {
  for (final week in weeks) {
    if (week.start == preferred) return week;
  }
  if (weeks.isEmpty) return null;
  // Fall back to the week containing today, else the first one, so opening the
  // tab always shows a week rather than an empty grid.
  final today = _mondayOf(DateTime.now());
  for (final week in weeks) {
    if (week.start == today) return week;
  }
  return weeks.first;
}

/// One week of the timetable, with its lessons flattened.
final class _Week {
  const _Week({required this.start, required this.lessons});

  final DateTime start;
  final List<Skola24ScheduleLesson> lessons;
}
