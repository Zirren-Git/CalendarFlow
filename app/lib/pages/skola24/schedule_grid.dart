import 'dart:math' as math;

import 'package:flow/helpers/color.dart';
import 'package:flow/helpers/date.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/helpers/event.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/models/school_location.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Height of one hour row.
const _hourHeight = 96.0;

/// Width of the time axis.
const _timeAxisWidth = 52.0;

/// Minimum width of a day column, so a lesson stays readable on a phone.
const _minDayWidth = 140.0;

/// Lessons that win when they overlap another, by lesson guid.
///
/// Marking a lesson preferred takes the lessons that clash with it out of the
/// day it shares with them, which is how the user says which of two parallel
/// subjects is theirs.
typedef PreferredLessons = Set<String>;

/// One week of the timetable, laid out as a grid.
///
/// The days of the week run across the top, the times of day down the side, and
/// each lesson is placed in its day at its hour. The colours come from the
/// school's timetable; the surfaces, borders and type come from the app's own
/// theme.
final class WeekTimetable extends StatelessWidget {
  const WeekTimetable({
    super.key,
    required this.lessons,
    required this.weekStart,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    this.loadedAt,
    this.hiddenLessonGuids = const {},
    this.preferredLessonGuids = const {},
    this.onLessonPressed,
    this.scrollController,
    this.infoText,
  });

  /// Lessons of the week being shown.
  final List<Skola24ScheduleLesson> lessons;

  /// Monday of the shown week.
  final DateTime weekStart;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onToday;

  /// When the timetable was fetched, shown once under the grid.
  final DateTime? loadedAt;

  /// Upstream ids of the lessons the user chose to hide.
  ///
  /// Skola24 can publish two subjects into the same slot for different groups.
  /// This is how the user says which of the overlapping ones they care about,
  /// and the choice is remembered by the caller.
  final Set<String> hiddenLessonGuids;

  /// Lessons that win when they overlap another.
  ///
  /// Skola24 can publish two subjects into the same slot for different groups.
  /// A lesson in this set is the one the user follows, and anything that
  /// clashes with it is not drawn in the day it shares with them.
  final PreferredLessons preferredLessonGuids;

  /// Called with a lesson the user tapped, to open its details.
  final ValueChanged<Skola24ScheduleLesson>? onLessonPressed;

  /// Holds the position of the grid's vertical scroll.
  ///
  /// Hiding a lesson settles through a settings change that rebuilds this
  /// whole page, and without a controller the new grid starts at the top.
  /// Held in by the page, the offset survives that rebuild.
  final ScrollController? scrollController;

  /// What this tab shows, kept under the grid so the timetable keeps the top
  /// of the screen. Empty hides the line.
  final String? infoText;

  /// The campuses each day of the week holds, keyed by ISO weekday.
  ///
  /// Built from the lessons’ own rooms, because the room is the only place
  /// the timetable says where the user is. A day with no lesson holds
  /// nothing, and its header then shows the weekday alone.
  static Map<int, List<SchoolLocation>> _placesByDay(
    List<Skola24ScheduleLesson> lessons,
  ) {
    final roomsByDay = <int, List<String?>>{};
    for (final lesson in lessons) {
      roomsByDay
          .putIfAbsent(lesson.start.weekday, () => <String?>[])
          .add(lesson.location);
    }
    return <int, List<SchoolLocation>>{
      for (final entry in roomsByDay.entries)
        entry.key: placesOfDay(entry.value),
    };
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;

    // The grid spans only the hours that carry lessons, with an hour of
    // padding at each end, so a school day that starts late is not preceded by
    // a screen of empty rows.
    final hours = activeHours(lessons);
    if (hours.isEmpty) {
      return Center(child: Text(localization.noEvents));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              IconButton(
                icon: const PhosphorIcon(PhosphorIconsLight.caretLeft),
                tooltip: localization.previous,
                onPressed: hasPrevious ? onPrevious : null,
              ),
              Expanded(
                child: Text(
                  '${DateFormat.MMMd(locale).formatCapitalized(weekStart)} – '
                  '${DateFormat.MMMd(locale).formatCapitalized(weekStart.addDays(6))}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton(onPressed: onToday, child: Text(localization.today)),
              IconButton(
                icon: const PhosphorIcon(PhosphorIconsLight.caretRight),
                tooltip: localization.next,
                onPressed: hasNext ? onNext : null,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dayWidth = math.max(
                (constraints.maxWidth - _timeAxisWidth) / 5,
                _minDayWidth,
              );
              return Column(
                children: [
                  _DayHeaders(
                    weekStart: weekStart,
                    dayWidth: dayWidth,
                    placesOfDay: _placesByDay(lessons),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: _timeAxisWidth + dayWidth * 5,
                        child: SingleChildScrollView(
                          controller: scrollController,
                          child: SizedBox(
                            height: hours.length * _hourHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _TimeAxis(hours: hours),
                                for (var day = 0; day < 5; day++)
                                  SizedBox(
                                    width: dayWidth,
                                    child: _DayColumn(
                                      day: day,
                                      hours: hours,
                                      weekStart: weekStart,
                                      lessons: lessons,
                                      hidden: hiddenLessonGuids,
                                      preferred: preferredLessonGuids,
                                      onLessonPressed: onLessonPressed,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (loadedAt != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              localization.skola24ScheduleLoaded(
                DateFormat.Hm(locale).format(loadedAt!.toLocal()),
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (infoText != null && infoText!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              infoText!,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// One lesson placed inside its day column.
///
/// A lesson only occupies part of the width of the day when another lesson
/// overlaps it, so [columnIndex] and [columnCount] together say how wide the
/// block is and how far from the left edge of the column it starts. A lesson
/// that overlaps nothing is 0 of 1 and fills the column.
final class PlacedLesson {
  const PlacedLesson({
    required this.lesson,
    required this.columnIndex,
    required this.columnCount,
  });

  final Skola24ScheduleLesson lesson;
  final int columnIndex;
  final int columnCount;

  bool get isOverlapped => columnCount > 1;

  double get leftFraction => columnIndex / columnCount;
  double get widthFraction => 1 / columnCount;
}

/// Lays a day's lessons out without any of them overlapping.
///
/// Two lessons that clash are placed side by side in the day column instead of
/// drawn on top of each other, which is what a school timetable does when two
/// subjects run in parallel for different groups. Overlaps are transitive: if
/// lesson A clashes with B and B clashes with C, all three share the column
/// width even though A and C never touch, because each still has to be
/// visible at its own hour.
///
/// Lessons are considered earliest first, so each one keeps the leftmost slot
/// that is already free at the time it starts.
///
/// [preferred] takes this further: a lesson in that set wins its clashes, so
/// the lessons it overlaps are left out of the day rather than squeezed beside
/// it. Two preferred lessons still share the column, because neither gives
/// way to the other.
List<PlacedLesson> placeLessons(
  List<Skola24ScheduleLesson> lessons, {
  PreferredLessons preferred = const {},
}) {
  final kept = preferred.isEmpty
      ? lessons
      : lessons.where((lesson) {
          // Dropped only when something preferred overlaps it, and only if the
          // lesson is not itself preferred.
          if (preferred.contains(lesson.lessonGuid)) return true;
          return !lessons.any(
            (other) =>
                other.lessonGuid != lesson.lessonGuid &&
                preferred.contains(other.lessonGuid) &&
                other.start.isBefore(lesson.end) &&
                lesson.start.isBefore(other.end),
          );
        }).toList();

  final sorted = List<Skola24ScheduleLesson>.of(kept)
    ..sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      return a.upstreamId.compareTo(b.upstreamId);
    });

  final placed = <PlacedLesson>[];

  // The group currently being laid out: the run of lessons connected through
  // overlaps, with the column each was given.
  var group = <PlacedLesson>[];
  // End of the last lesson put in each column of the group.
  var columns = <DateTime>[];

  void sealGroup() {
    if (group.isEmpty) return;
    final count = math.max(columns.length, 1);
    for (final entry in group) {
      placed.add(
        PlacedLesson(
          lesson: entry.lesson,
          columnIndex: entry.columnIndex,
          columnCount: count,
        ),
      );
    }
    group = [];
    columns = [];
  }

  for (final lesson in sorted) {
    final clashes = group.any(
      (entry) =>
          entry.lesson.start.isBefore(lesson.end) &&
          lesson.start.isBefore(entry.lesson.end),
    );
    if (group.isNotEmpty && !clashes) {
      sealGroup();
    }

    var column = 0;
    while (column < columns.length && columns[column].isAfter(lesson.start)) {
      column++;
    }
    if (column == columns.length) {
      columns.add(lesson.end);
    } else {
      columns[column] = lesson.end;
    }
    group.add(
      PlacedLesson(lesson: lesson, columnIndex: column, columnCount: 1),
    );
  }
  sealGroup();

  // Restore the timetable's own order so the day reads top to bottom.
  placed.sort((a, b) => a.lesson.start.compareTo(b.lesson.start));
  return placed;
}

/// Hours of the day that carry a lesson, with one hour of padding at each end.
List<int> activeHours(List<Skola24ScheduleLesson> lessons) {
  if (lessons.isEmpty) return const [];
  var first = 23;
  var last = 0;
  for (final lesson in lessons) {
    first = math.min(first, lesson.start.hour);
    last = math.max(last, lesson.end.hour == 0 ? 24 : lesson.end.hour);
  }
  first = math.max(0, first - 1);
  last = math.min(24, last + 1);
  if (last <= first) return const [];
  return [for (var hour = first; hour < last; hour++) hour];
}

/// Distance in hours from the first displayed hour to [time].
double hourOffset(DateTime time, int firstHour) =>
    (time.hour + time.minute / 60) - firstHour;

/// Length of a lesson in hours.
double durationHours(DateTime start, DateTime end) =>
    end.difference(start).inMinutes / 60;

final class _DayHeaders extends StatelessWidget {
  const _DayHeaders({
    required this.weekStart,
    required this.dayWidth,
    this.placesOfDay = const {},
  });

  final DateTime weekStart;
  final double dayWidth;

  /// The campuses each day of the week holds, keyed by ISO weekday.
  ///
  /// Empty when the caller has no rooms to read them from, in which case the
  /// header shows the weekday and the date alone.
  final Map<int, List<SchoolLocation>> placesOfDay;

  /// The campuses of [places] as one short label, for a day header.
  ///
  /// One campus is shown as its name; two are shown as the one the day
  /// starts on and the one it ends on, because that is what tells the user
  /// whether they have to travel during the day.
  String _campusLabel(List<SchoolLocation>? places) {
    if (places == null || places.isEmpty) return '—';
    if (places.length == 1) return locationLabel(places.first);
    return '${locationLabel(places.first)} → ${locationLabel(places.last)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final today = DateTime.now().onlyDate();
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          const SizedBox(width: _timeAxisWidth),
          for (var day = 0; day < 5; day++)
            SizedBox(
              width: dayWidth,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat.E(locale)
                          .formatCapitalized(weekStart.addDays(day)),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      DateFormat.d(locale).format(weekStart.addDays(day)),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: weekStart.addDays(day) == today
                            ? FontWeight.bold
                            : null,
                        color: weekStart.addDays(day) == today
                            ? theme.colorScheme.primary
                            : null,
                      ),
                    ),
                    // Where the user is that day, so the week answers which
                    // campus they have to be on without opening a day.
                    Text(
                      _campusLabel(placesOfDay[day + 1]),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final class _TimeAxis extends StatelessWidget {
  const _TimeAxis({required this.hours});

  final List<int> hours;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: _timeAxisWidth,
      child: Column(
        children: [
          for (final hour in hours)
            SizedBox(
              height: _hourHeight,
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 6, top: 2),
                  child: Text(
                    '${hour.toString().padLeft(2, '0')}:00',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One day column: the hour separators, with the lessons of that day on top.
/// The colour a lesson is drawn in, or null to use the themed fallback.
Color? _lessonColor(
  Skola24ScheduleLesson lesson,
  bool useScheduleColors,
  Brightness brightness,
) {
  if (!useScheduleColors) return null;
  // Bound to a local so the null check narrows a nullable field.
  final hex = lesson.color;
  if (hex == null || hex.isEmpty) return null;
  final parsed = parseCalendarItemColor(hex);
  if (parsed == null) return null;
  return fitSurfaceColor(parsed, brightness);
}

final class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.day,
    required this.hours,
    required this.weekStart,
    required this.lessons,
    required this.hidden,
    required this.preferred,
    this.onLessonPressed,
  });

  /// 0 is Monday through 4 is Friday.
  final int day;
  final List<int> hours;
  final DateTime weekStart;
  final List<Skola24ScheduleLesson> lessons;

  /// Upstream ids of the lessons to leave out of this day.
  final Set<String> hidden;

  /// Lessons that win when they overlap another in this day.
  final PreferredLessons preferred;

  final ValueChanged<Skola24ScheduleLesson>? onLessonPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.read<SettingsCubit>().state;
    final dayLessons = lessons
        .where(
          (lesson) =>
              lesson.start.weekday - DateTime.monday == day &&
              !hidden.contains(lesson.lessonGuid),
        )
        .toList();
    final firstHour = hours.first;
    final useScheduleColors = settings.useScheduleColors;

    // Overlapping lessons share the width of the day instead of being drawn on
    // top of each other, so every one of them stays readable.
    final placed = placeLessons(dayLessons, preferred: preferred);

    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          // Hour separators, drawn beneath the lessons.
          Column(
            children: [
              for (var i = 0; i < hours.length; i++)
                Container(
                  height: _hourHeight,
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          for (final entry in placed)
            _LessonBlock(
              lesson: entry.lesson,
              top: hourOffset(entry.lesson.start, firstHour) * _hourHeight,
              height: math.max(
                durationHours(entry.lesson.start, entry.lesson.end) *
                    _hourHeight,
                28,
              ),
              left: entry.leftFraction * constraints.maxWidth,
              width: entry.widthFraction * constraints.maxWidth,
              isOverlapped: entry.isOverlapped,
              color: _lessonColor(
                entry.lesson,
                useScheduleColors,
                Theme.of(context).brightness,
              ),
              onPressed: onLessonPressed == null
                  ? null
                  : () => onLessonPressed!(entry.lesson),
            ),
        ],
      ),
    );
  }
}

/// One lesson placed in the grid.
final class _LessonBlock extends StatelessWidget {
  const _LessonBlock({
    required this.lesson,
    required this.top,
    required this.height,
    required this.left,
    required this.width,
    required this.color,
    this.isOverlapped = false,
    this.onPressed,
  });

  final Skola24ScheduleLesson lesson;
  final double top;
  final double height;

  /// Where inside the day column this block starts, in pixels.
  final double left;

  /// How wide this block is, in pixels.
  final double width;
  final Color? color;

  /// Whether another lesson shares this slot, which makes the block narrower
  /// and therefore needs a tighter label budget.
  final bool isOverlapped;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // When the school does not publish a subject colour, the block takes a
    // stable accent derived from the subject name, so a subject keeps one colour
    // across the grid.
    final accent = plannerAccentFor(lesson.name, plannerColorsOf(context));
    final background = color ?? accent;
    // The block's colour is drawn on the block, so the foreground has to be
    // chosen from the block itself: a pale subject colour on the dark theme
    // still needs dark text, and a theme token is light there.
    final onBackground = onColorFor(background);

    return Positioned(
      top: top,
      left: left,
      width: width,
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lesson.name.isEmpty ? '—' : lesson.name,
                    maxLines: _nameLines,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: onBackground,
                    ),
                  ),
                  if (height >= 40 && lesson.location.isNotEmpty)
                    Text(
                      lesson.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: onBackground,
                      ),
                    ),
                  if (height >= 56 && !isOverlapped)
                    Text(
                      '${_hhmm(lesson.start)}–${_hhmm(lesson.end)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: onBackground,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A lesson sharing its slot has half the width, so it can show one line of
  /// its name where a full-width one can show two.
  int get _nameLines {
    if (isOverlapped) return 1;
    if (height < 40) return 1;
    return 2;
  }

  static String _hhmm(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';
}
