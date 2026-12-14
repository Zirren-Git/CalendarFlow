import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/task.dart';
import 'package:flow/helpers/color.dart';
import 'package:flow/helpers/date.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/pages/tasks/page.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// The screen the app opens on: what today holds.
///
/// It answers one question, in the order a student asks it: which lessons do I
/// have today and when, and is there a test. Everything else in the app is a
/// tab of its own, so nothing here needs to repeat it.
///
/// The lessons and the tests are read from the timetable rather than fetched
/// again, so opening the app does not double the traffic the schedule tab
/// already caused. A lesson that has already finished is greyed rather than
/// removed, because the day still shows what it held.
class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key});

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

final class _OverviewPageState extends State<OverviewPage> {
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

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return FlowNavigation(
      title: localizations.overview,
      body: BlocBuilder<Skola24Cubit, Skola24State>(
        builder: (context, skola24) {
          final lessons = [
            for (final day in skola24.scheduleDays)
              if (day.date == today)
                for (final lesson in day.lessons) lesson,
          ]..sort((left, right) => left.start.compareTo(right.start));

          return BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtc) {
              final tests = [
                for (final day in gtc.testDays)
                  if (day.date == today)
                    for (final test in day.tests) test,
              ];

              return BlocBuilder<AlarmCubit, AlarmState>(
                builder: (context, alarm) {
                  final upcoming = [
                    for (final entry in alarm.alarms)
                      if (entry.isActive && entry.date.isAfter(now)) entry,
                  ]..sort((left, right) => left.date.compareTo(right.date));

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _OverviewHeading(date: now, locale: locale),
                            const SizedBox(height: 16),
                            _OverviewSection(
                              title: localizations.lessons,
                              emptyText: localizations.noLessonsToday,
                              icon: PhosphorIconsLight.graduationCap,
                              route: '/schedule',
                              routeLabel: localizations.schedule,
                              child: _LessonList(
                                lessons: lessons,
                                locale: locale,
                                now: now,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (tests.isNotEmpty) ...[
                              _OverviewSection(
                                title: localizations.gtcTestsTitle,
                                emptyText: localizations.noTestsToday,
                                icon: PhosphorIconsLight.calendarCheck,
                                route: '/tests',
                                routeLabel: localizations.gtcTestsTitle,
                                child: _TestList(tests: tests, locale: locale),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (upcoming.isNotEmpty)
                              _OverviewSection(
                                title: localizations.nextReminders,
                                emptyText: '',
                                icon: PhosphorIconsLight.alarm,
                                route: null,
                                routeLabel: null,
                                child: _ReminderList(
                                  reminders: upcoming,
                                  locale: locale,
                                ),
                              ),
                            const SizedBox(height: 12),
                            // The tasks have no page of their own any more,
                            // so the section links nowhere; tapping a task
                            // opens its editor directly.
                            _OverviewSection(
                              title: localizations.tasks,
                              emptyText: localizations.noTasksToday,
                              icon: PhosphorIconsLight.checkSquare,
                              route: null,
                              routeLabel: null,
                              child: BlocBuilder<TaskCubit, List<SchoolTask>>(
                                builder: (context, tasks) {
                                  final due = tasks
                                      .where(
                                        (task) =>
                                            task.dueAt == null ||
                                            !task.dueAt!.isBefore(today),
                                      )
                                      .toList(growable: false);
                                  return _TaskList(
                                    tasks: due,
                                    onOpen: (task) =>
                                        showTaskEditor(context, task: task),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              localizations.overviewDescription,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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

/// The date, written large enough to be the first thing read.
final class _OverviewHeading extends StatelessWidget {
  const _OverviewHeading({required this.date, required this.locale});

  final DateTime date;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          DateFormat.yMMMMEEEEd(locale).formatCapitalized(date),
          style: theme.textTheme.headlineSmall,
        ),
      ],
    );
  }
}

/// A titled block of the overview, with a way through to its tab.
final class _OverviewSection extends StatelessWidget {
  const _OverviewSection({
    required this.title,
    required this.emptyText,
    required this.icon,
    required this.route,
    required this.routeLabel,
    required this.child,
  });

  final String title;

  /// Shown in place of [child] when the section holds nothing.
  final String emptyText;
  final IconData icon;
  final String? route;
  final String? routeLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PhosphorIcon(icon, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
                if (route != null && routeLabel != null)
                  TextButton(
                    onPressed: () => context.go(route!),
                    child: Text(routeLabel!),
                  ),
              ],
            ),
            const Divider(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

/// One lesson, with the hours it runs, dimmed once it is over.
final class _LessonList extends StatelessWidget {
  const _LessonList({
    required this.lessons,
    required this.locale,
    required this.now,
  });

  final List<Skola24ScheduleLesson> lessons;
  final String locale;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (lessons.isEmpty) {
      return _EmptyRows(text: AppLocalizations.of(context).noLessonsToday);
    }
    return Column(
      children: [
        for (final lesson in lessons)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => context.go('/schedule'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(
                      '${DateFormat.Hm(locale).format(lesson.start)}\n'
                      '${DateFormat.Hm(locale).format(lesson.end)}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Container(
                    width: 3,
                    height: 32,
                    margin: const EdgeInsets.only(right: 12),
                    color: lesson.color == null
                        ? theme.colorScheme.secondaryContainer
                        : fitSurfaceColor(
                            _parseHex(lesson.color!),
                            theme.brightness,
                          ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lesson.name.isEmpty ? '—' : lesson.name,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            decoration: lesson.end.isBefore(now)
                                ? TextDecoration.lineThrough
                                : null,
                            color: lesson.end.isBefore(now)
                                ? theme.colorScheme.onSurfaceVariant
                                : null,
                          ),
                        ),
                        if (lesson.location.isNotEmpty)
                          Text(
                            lesson.location,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The tests of the day, which carry a date rather than a time of day.
final class _TestList extends StatelessWidget {
  const _TestList({required this.tests, required this.locale});

  final List<GtcTest> tests;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final test in tests)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => context.go('/tests'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  PhosphorIcon(
                    PhosphorIconsLight.calendarCheck,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          test.name.isEmpty ? '—' : test.name,
                          style: theme.textTheme.bodyLarge,
                        ),
                        if (test.description.isNotEmpty)
                          Text(
                            test.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The reminders still to come today, soonest first.
final class _ReminderList extends StatelessWidget {
  const _ReminderList({required this.reminders, required this.locale});

  final List<Alarm> reminders;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final alarm in reminders.take(4))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              children: [
                PhosphorIcon(
                  PhosphorIconsLight.alarm,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(alarm.title)),
                Text(
                  DateFormat.Hm(locale).format(alarm.date),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The school tasks still open, with a way to open any of them.
final class _TaskList extends StatelessWidget {
  const _TaskList({required this.tasks, required this.onOpen});

  final List<SchoolTask> tasks;
  final void Function(SchoolTask task) onOpen;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return _EmptyRows(text: AppLocalizations.of(context).noTasksToday);
    }
    return Column(
      children: [
        for (final task in tasks.take(6))
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onOpen(task),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  const PhosphorIcon(PhosphorIconsLight.checkSquare),
                  const SizedBox(width: 12),
                  Expanded(child: Text(task.title)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A quiet line where a section has nothing in it.
final class _EmptyRows extends StatelessWidget {
  const _EmptyRows({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A subject colour the timetable published, or the themed fallback when it is
/// missing or malformed.
Color _parseHex(String hex) {
  final value = hex.replaceFirst('#', '');
  if (value.length != 6) return const Color(0xFF000000);
  final parsed = int.tryParse(value, radix: 16);
  if (parsed == null) return const Color(0xFF000000);
  return Color(0xFF000000 | parsed);
}
