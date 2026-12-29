import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/helpers/event.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/pages/tasks/page.dart';
import 'package:flow/widgets/event_card.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Radius of the pill that marks the selected day in the date strip.
///
/// Pill rather than circle: the strip is a row of seven equal-width targets,
/// and a circle inside it leaves empty space at each end that reads as a gap
/// rather than as a selection.
const double _kDateStripPillRadius = 14;

/// Days of the week the strip shows.
const int _kWeekLength = 7;

/// The screen that opens on first launch: "My Day", a vertical stack of the
/// day's modular blocks.
///
/// A month or week grid answers "when am I busy", which is a question the user
/// asks rarely. What they want on opening the app is today, so the page is one
/// scrollable column of blocks that each answer one question about the selected
/// day, and the selected day is changed with a compact strip above them.
class MyDayPage extends StatefulWidget {
  const MyDayPage({super.key});

  @override
  State<MyDayPage> createState() => _MyDayPageState();
}

class _MyDayPageState extends State<MyDayPage> {
  DateTime _currentDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final skola24 = context.read<Skola24Cubit>();
      if (skola24.state.scheduleDays.isEmpty) skola24.loadSchedule();
      final gtc = context.read<GtcCubit>();
      if (gtc.state.testDays.isEmpty) gtc.loadTests();
    });
  }

  /// The Monday of the week [_currentDate] falls in.
  DateTime get _monday {
    final dow = _currentDate.weekday;
    return DateTime(
      _currentDate.year,
      _currentDate.month,
      _currentDate.day,
    ).subtract(Duration(days: dow - 1));
  }

  /// The seven days of the current week, Monday first.
  List<DateTime> get _weekDays =>
      [for (var i = 0; i < _kWeekLength; i++) _monday.add(Duration(days: i))];

  void _shiftWeek(int weeks) => setState(() {
    _currentDate = DateTime(
      _currentDate.year,
      _currentDate.month,
      _currentDate.day,
    ).add(Duration(days: weeks * _kWeekLength));
  });

  bool _isSameDay(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);

    return FlowNavigation(
      title: localizations.myDay,
      body: BlocBuilder<Skola24Cubit, Skola24State>(
        builder: (context, skola24) {
          final lessonsOfDay = skola24.scheduleDays
              .where((day) => _isSameDay(day.date, _currentDate))
              .expand((day) => day.lessons)
              .toList()
            ..sort((left, right) => left.start.compareTo(right.start));

          return BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtc) {
              final testsOfDay = gtc.testDays
                  .where((day) => _isSameDay(day.date, _currentDate))
                  .expand((day) => day.tests)
                  .toList();

              return BlocBuilder<AlarmCubit, AlarmState>(
                builder: (context, alarm) {
                  final remindersOfDay = alarm.alarms
                      .where(
                        (entry) =>
                            entry.isActive &&
                            _isSameDay(entry.date, _currentDate),
                      )
                      .toList()
                    ..sort(
                      (left, right) => left.date.compareTo(right.date),
                    );

                  return BlocBuilder<TaskCubit, List<SchoolTask>>(
                    builder: (context, tasks) {
                      // A task belongs to the selected day when it is due that
                      // day, or when it carries no due date at all and the day
                      // is today: an undated task is a "sometime" job, and
                      // piling them under every other day would be noise.
                      final today = DateTime.now();
                      final dueTasks = tasks.where((task) {
                        if (task.dueAt == null) {
                          return _isSameDay(_currentDate, today);
                        }
                        return _isSameDay(task.dueAt!, _currentDate);
                      }).toList();

                      return _MyDayBody(
                        weekDays: _weekDays,
                        selectedDate: _currentDate,
                        today: today,
                        lessons: lessonsOfDay,
                        tests: testsOfDay,
                        reminders: remindersOfDay,
                        tasks: dueTasks,
                        onPreviousWeek: () => _shiftWeek(-1),
                        onNextWeek: () => _shiftWeek(1),
                        onSelectDate: (date) =>
                            setState(() => _currentDate = date),
                        onToggleTask: (task) =>
                            context.read<TaskCubit>().toggleTask(task.id),
                        onOpenTask: (task) =>
                            showTaskEditor(context, task: task),
                        isSameDay: _isSameDay,
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

/// The scrollable column of blocks that makes up a day.
class _MyDayBody extends StatelessWidget {
  const _MyDayBody({
    required this.weekDays,
    required this.selectedDate,
    required this.today,
    required this.lessons,
    required this.tests,
    required this.reminders,
    required this.tasks,
    required this.onPreviousWeek,
    required this.onNextWeek,
    required this.onSelectDate,
    required this.onToggleTask,
    required this.onOpenTask,
    required this.isSameDay,
  });

  final List<DateTime> weekDays;
  final DateTime selectedDate;
  final DateTime today;
  final List<Skola24ScheduleLesson> lessons;
  final List<GtcTest> tests;
  final List<Alarm> reminders;
  final List<SchoolTask> tasks;
  final VoidCallback onPreviousWeek;
  final VoidCallback onNextWeek;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<SchoolTask> onToggleTask;
  final ValueChanged<SchoolTask> onOpenTask;
  final bool Function(DateTime, DateTime) isSameDay;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final openTasks = tasks.where((task) => !task.done).length;
    final isEmpty =
        lessons.isEmpty && tests.isEmpty && reminders.isEmpty && tasks.isEmpty;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DateStrip(
                  weekDays: weekDays,
                  selectedDate: selectedDate,
                  today: today,
                  onPreviousWeek: onPreviousWeek,
                  onNextWeek: onNextWeek,
                  onSelectDate: onSelectDate,
                  isSameDay: isSameDay,
                ),
                const SizedBox(height: 16),
                _FocusBanner(
                  lessonsCount: lessons.length,
                  testsCount: tests.length,
                  tasksCount: openTasks,
                ),
                const SizedBox(height: 16),
                _SectionTitle(
                  title: localizations.timeline,
                  icon: PhosphorIconsLight.clock,
                ),
                if (isEmpty)
                  _EmptyCard(message: localizations.nothingScheduled),
                for (final lesson in lessons) _LessonCard(lesson: lesson),
                for (final test in tests) _TestCard(test: test),
                for (final reminder in reminders)
                  _ReminderCard(reminder: reminder),
                const SizedBox(height: 8),
                _SectionTitle(
                  title: localizations.tasks,
                  icon: PhosphorIconsLight.checkSquare,
                ),
                _TasksSection(
                  tasks: tasks,
                  onToggleDone: onToggleTask,
                  onOpenTask: onOpenTask,
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: () => context.go('/schedule'),
                    icon: const PhosphorIcon(PhosphorIconsLight.graduationCap),
                    label: Text(localizations.schedule),
                  ),
                ),
                Text(
                  localizations.overviewDescription,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The compact week strip at the top of the page.
///
/// The selected day is a rounded pill in the accent colour, and today is
/// ringed rather than filled, so a day that is both today and selected shows
/// the selection and the ring together.
class _DateStrip extends StatelessWidget {
  const _DateStrip({
    required this.weekDays,
    required this.selectedDate,
    required this.today,
    required this.onPreviousWeek,
    required this.onNextWeek,
    required this.onSelectDate,
    required this.isSameDay,
  });

  final List<DateTime> weekDays;
  final DateTime selectedDate;
  final DateTime today;
  final VoidCallback onPreviousWeek;
  final VoidCallback onNextWeek;
  final ValueChanged<DateTime> onSelectDate;
  final bool Function(DateTime, DateTime) isSameDay;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          onPressed: onPreviousWeek,
          tooltip: localizations.previousWeek,
          icon: const PhosphorIcon(PhosphorIconsLight.caretLeft),
        ),
        for (final date in weekDays)
          Expanded(
            child: _DatePill(
              date: date,
              selected: isSameDay(date, selectedDate),
              isToday: isSameDay(date, today),
              onTap: () => onSelectDate(date),
              locale: locale,
            ),
          ),
        IconButton(
          onPressed: onNextWeek,
          tooltip: localizations.nextWeek,
          icon: const PhosphorIcon(PhosphorIconsLight.caretRight),
        ),
      ],
    );
  }
}

/// One day in the strip: a pill when selected, plain otherwise.
class _DatePill extends StatelessWidget {
  const _DatePill({
    required this.date,
    required this.selected,
    required this.isToday,
    required this.onTap,
    required this.locale,
  });

  final DateTime date;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DateFormat.E(locale).format(date),
            style: theme.textTheme.labelSmall?.copyWith(
              color: selected ? accent : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: double.infinity,
            height: 38,
            decoration: BoxDecoration(
              color: selected ? accent : Colors.transparent,
              borderRadius: BorderRadius.circular(_kDateStripPillRadius),
              border: isToday && !selected
                  ? Border.all(color: accent, width: 1.5)
                  : null,
            ),
            child: Center(
              child: Text(
                '${date.day}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small heading that separates the blocks of the page.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          PhosphorIcon(
            icon,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// The compact summary banner at the top of the blocks.
class _FocusBanner extends StatelessWidget {
  const _FocusBanner({
    required this.lessonsCount,
    required this.testsCount,
    required this.tasksCount,
  });

  final int lessonsCount;
  final int testsCount;
  final int tasksCount;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final total = lessonsCount + testsCount + tasksCount;
    // The headline is the whole point of the banner, so it is a sentence the
    // user can read in one glance rather than three numbers to add up.
    final headline = total == 0
        ? localizations.nothingScheduled
        : [
            if (lessonsCount > 0) '${localizations.lessons}: $lessonsCount',
            if (testsCount > 0) '${localizations.gtcTestsTitle}: $testsCount',
            if (tasksCount > 0) '${localizations.tasks}: $tasksCount',
          ].join('  -  ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primary.withValues(alpha: 0.22),
            theme.colorScheme.primary.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizations.myDay,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  headline,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: pastelText(
                      theme.colorScheme.primary,
                      theme.brightness,
                    ),
                  ),
                ),
              ],
            ),
          ),
          PhosphorIcon(
            total == 0
                ? PhosphorIconsLight.coffee
                : PhosphorIconsLight.calendarCheck,
            color: theme.colorScheme.primary,
          ),
        ],
      ),
    );
  }
}

/// The empty state, shown when the selected day carries nothing.
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A lesson, drawn as a tinted time-blocking card.
class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.lesson});

  final Skola24ScheduleLesson lesson;

  @override
  Widget build(BuildContext context) {
    final lines = lesson.description
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    return EventCard(
      title: lesson.name,
      color:
          _parseHex(lesson.color) ?? CalendarItemCategory.lesson.getColor(),
      icon: PhosphorIconsLight.bookOpen,
      subtitle: lines.where((line) => line != lesson.name).join(' - '),
      location: lesson.location.isEmpty ? null : lesson.location,
      start: lesson.start,
      end: lesson.end,
    );
  }
}

/// A test, drawn the same way as a lesson so the timeline reads as one list.
class _TestCard extends StatelessWidget {
  const _TestCard({required this.test});

  final GtcTest test;

  @override
  Widget build(BuildContext context) {
    return EventCard(
      title: test.name.isEmpty ? '-' : test.name,
      color: CalendarItemCategory.exam.getColor(),
      icon: PhosphorIconsLight.pencilSimpleLine,
      subtitle: test.description.isEmpty ? null : test.description,
      // The upstream schedule gives a test a calendar date and no time of day,
      // so the card carries a date and no times.
      start: test.date,
    );
  }
}

/// A reminder on the selected day.
class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.reminder});

  final Alarm reminder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EventCard(
      title: reminder.title,
      color: theme.colorScheme.primary,
      icon: PhosphorIconsLight.alarm,
      start: reminder.date,
    );
  }
}

/// The checklist block.
///
/// A circular checkbox with a strikethrough and dimmed text for done items is
/// the whole spec here: the shape says "checkbox", the strike says "done", and
/// the dimming says "not for now" without hiding it from the list.
class _TasksSection extends StatelessWidget {
  const _TasksSection({
    required this.tasks,
    required this.onToggleDone,
    required this.onOpenTask,
  });

  final List<SchoolTask> tasks;
  final ValueChanged<SchoolTask> onToggleDone;
  final ValueChanged<SchoolTask> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);

    if (tasks.isEmpty) {
      return _EmptyCard(message: localizations.noTasksToday);
    }

    final locale = Localizations.localeOf(context).languageCode;

    return Column(
      children: [
        for (final task in tasks)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(plannerCardRadius),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(plannerCardRadius),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                onTap: () => onOpenTask(task),
                leading: Checkbox(
                  value: task.done,
                  onChanged: (_) => onToggleDone(task),
                  shape: const CircleBorder(),
                ),
                title: Text(
                  task.title,
                  style: TextStyle(
                    decoration: task.done
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    // A completed task is dimmed rather than removed: the user
                    // still wants to see it was done, and the opacity does that
                    // without competing with what is left.
                    color: task.done
                        ? theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.55,
                          )
                        : theme.colorScheme.onSurface,
                  ),
                ),
                subtitle: task.dueAt == null
                    ? null
                    : Text(DateFormat.yMMMEd(locale).format(task.dueAt!)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Parses a `#RRGGBB` hex colour, returning null for a malformed one.
///
/// A malformed colour is the caller's signal to fall back to the category
/// colour rather than to guess a replacement.
Color? _parseHex(String? hex) {
  if (hex == null) return null;
  final value = hex.replaceFirst('#', '');
  if (value.length != 6) return null;
  final parsed = int.tryParse(value, radix: 16);
  if (parsed == null) return null;
  return Color(0xFF000000 | parsed);
}