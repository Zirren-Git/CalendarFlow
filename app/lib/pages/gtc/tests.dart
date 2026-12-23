import 'package:flow/helpers/date.dart';
import 'package:flow/api/school_matching.dart';
import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/models/school_task.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../widgets/paging/error.dart';
import '../tasks/page.dart';

/// The GTC tests, on a tab of their own.
///
/// The upstream schedule carries no time of day, only the calendar date, so a
/// test is a whole-day entry and the tab reads as a list of days rather than the
/// time grid the lesson timetable uses. The colours and surfaces come from the
/// app's own theme.
class GtcTestsPage extends StatefulWidget {
  const GtcTestsPage({super.key});

  @override
  State<GtcTestsPage> createState() => _GtcTestsPageState();
}

final class _GtcTestsPageState extends State<GtcTestsPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<GtcCubit>().loadTests();
    });
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return BlocBuilder<SettingsCubit, FlowSettings>(
      builder: (settingsContext, settings) {
        final excluded = settings.gtcHiddenTests.toSet();
        final showPast = settings.gtcShowPastTests;
        return BlocBuilder<GtcCubit, GtcState>(
          builder: (context, state) => FlowNavigation(
            title: localization.gtcTestsTitle,
            actions: [
              if (excluded.isNotEmpty)
                IconButton(
                  icon: const PhosphorIcon(PhosphorIconsLight.eyeSlash),
                  tooltip: localization.gtcHiddenTests(excluded.length),
                  onPressed: () => _showExcluded(settingsContext, state),
                ),
              // Which way the list reads: ahead only, or back over what has happened. The
              // arrow says which, so the choice is visible without opening the
              // settings page as well.
              IconButton(
                icon: PhosphorIcon(
                  showPast
                      ? PhosphorIconsLight.arrowLeft
                      : PhosphorIconsLight.arrowRight,
                ),
                tooltip: localization.gtcShowPastTests,
                onPressed: () => settingsContext
                    .read<SettingsCubit>()
                    .changeGtcShowPastTests(!showPast),
              ),
              IconButton(
                icon: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
                tooltip: localization.gtcTestsRefresh,
                onPressed: state.testLoading
                    ? null
                    : () => context.read<GtcCubit>().loadTests(force: true),
              ),
            ],
            body: _GtcTestsBody(
              state: state,
              excluded: excluded,
              showPast: showPast,
              onTestPressed: (test) => _openTest(context, test),
            ),
          ),
        );
      },
    );
  }

  /// Opens the details of [test], where it can be excluded again.
  void _openTest(BuildContext context, GtcTest test) {
    final settingsCubit = context.read<SettingsCubit>();
    final localization = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => ResponsiveAlertDialog(
        title: Text(test.name),
        constraints: const BoxConstraints(maxWidth: LeapBreakpoints.compact),
        content: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.calendar),
              title: Text(
                DateFormat.yMMMMEEEEd(
                  Localizations.localeOf(context).languageCode,
                ).formatCapitalized(test.date),
              ),
            ),
            if (test.description.isNotEmpty)
              ListTile(
                leading: const PhosphorIcon(PhosphorIconsLight.note),
                title: Text(test.description),
              ),
            _SuggestedLessons(test: test),
            ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.plusCircle),
              title: Text(localization.addTask),
              subtitle: Text(test.name),
              onTap: () {
                Navigator.of(context).pop();
                showTaskEditor(
                  context,
                  linkKind: SchoolLinkKind.test,
                  linkId: test.activityId,
                  linkTitle: test.name,
                );
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.eyeSlash),
              title: Text(localization.gtcExcludeTest),
              subtitle: Text(localization.gtcExcludeTestHint),
              onTap: () {
                final hidden = Set<String>.of(
                  settingsCubit.state.gtcHiddenTests,
                )..add(test.activityId);
                settingsCubit.changeGtcHiddenTests(hidden.toList());
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(localization.close),
          ),
        ],
      ),
    );
  }

  /// Lists the tests currently excluded, each with a way to include it again.
  void _showExcluded(BuildContext context, GtcState state) {
    final localization = AppLocalizations.of(context);
    final settingsCubit = context.read<SettingsCubit>();
    final excluded = settingsCubit.state.gtcHiddenTests.toSet();
    final shown = <String>{};
    final tests = <GtcTest>[];
    for (final day in state.testDays) {
      for (final test in day.tests) {
        if (!excluded.contains(test.activityId)) continue;
        if (!shown.add(test.activityId)) continue;
        tests.add(test);
      }
    }

    showDialog<void>(
      context: context,
      builder: (context) => ResponsiveAlertDialog(
        title: Text(localization.gtcHiddenTests(excluded.length)),
        constraints: const BoxConstraints(maxWidth: LeapBreakpoints.compact),
        content: SizedBox(
          width: double.maxFinite,
          child: tests.isEmpty
              ? Text(localization.gtcNoExcludedTests)
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: tests.length,
                  itemBuilder: (context, index) {
                    final test = tests[index];
                    return ListTile(
                      leading: const PhosphorIcon(
                        PhosphorIconsLight.graduationCap,
                      ),
                      title: Text(test.name.isEmpty ? '—' : test.name),
                      subtitle: Text(
                        DateFormat.yMd(
                          Localizations.localeOf(context).languageCode,
                        ).formatCapitalized(test.date),
                      ),
                      trailing: IconButton(
                        icon: const PhosphorIcon(PhosphorIconsLight.eye),
                        tooltip: localization.gtcIncludeTest,
                        onPressed: () {
                          final remaining = Set<String>.of(excluded)
                            ..remove(test.activityId);
                          settingsCubit.changeGtcHiddenTests(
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
              settingsCubit.changeGtcHiddenTests(const []);
              Navigator.of(context).pop();
            },
            child: Text(localization.gtcIncludeAll),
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

final class _SuggestedLessons extends StatelessWidget {
  const _SuggestedLessons({required this.test});

  final GtcTest test;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final lessons = context
        .read<Skola24Cubit>()
        .state
        .scheduleDays
        .expand((day) => day.lessons)
        .toList(growable: false);
    final matches = matchesForTest(
      test: test,
      lessons: lessons.map(matchableLesson).toList(growable: false),
    ).take(3).toList();
    if (matches.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const Divider(height: 1),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16, top: 12, bottom: 4),
            child: Text(
              localizations.matchLessons,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
        for (final match in matches)
          ListTile(
            leading: const PhosphorIcon(PhosphorIconsLight.link),
            title: Text(match.lesson.name ?? ''),
            subtitle: Text(_reason(context, match)),
          ),
      ],
    );
  }

  String _reason(BuildContext context, LessonTestMatch match) {
    final localizations = AppLocalizations.of(context);
    if (match.matchedTeacher && match.matchedParts.isNotEmpty) {
      return localizations.matchReasonBoth;
    }
    if (match.matchedTeacher) return localizations.matchReasonTeacher;
    if (match.matchedParts.isNotEmpty) return localizations.matchReasonSubject;
    return localizations.matchReasonUnknown;
  }
}

final class _GtcTestsBody extends StatelessWidget {
  const _GtcTestsBody({
    required this.state,
    required this.excluded,
    required this.showPast,
    required this.onTestPressed,
  });

  final GtcState state;
  final Set<String> excluded;

  /// Whether tests that already happened are listed too. Off by default, so the
  /// tab starts at today and only shows what is still ahead.
  final bool showPast;
  final ValueChanged<GtcTest> onTestPressed;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final cubit = context.read<GtcCubit>();

    if (state.testLoading && state.testDays.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.testError != null && state.testDays.isEmpty) {
      return ErrorIndicatorDisplay(
        onTryAgain: () => cubit.loadTests(force: true),
      );
    }

    final hasSelection = cubit.state.selectedClassCode.isNotEmpty;
    final days = visibleGtcTestDays(
      state.testDays,
      showPast: showPast,
      now: DateTime.now(),
    );
    if (!hasSelection || state.testDays.isEmpty || days.isEmpty) {
      final colors = plannerColorsOf(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(plannerSpaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PhosphorIcon(PhosphorIconsLight.calendarBlank, size: 40),
              const SizedBox(height: plannerSpaceM),
              Text(
                hasSelection
                    ? localization.noEvents
                    : localization.gtcTestsNoSelection,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: plannerSpaceS),
              Text(
                localization.gtcTestsInfo,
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

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(plannerSpaceM),
            itemCount: days.length,
            itemBuilder: (context, index) {
              final day = days[index];
              final colors = plannerColorsOf(context);
              final tests = day.tests
                  .where((test) => !excluded.contains(test.activityId))
                  .toList();
              if (tests.isEmpty) return const SizedBox.shrink();
              // A day of tests reads as one Planner card: the card surface, the
              // hairline edge, the one card radius and planner spacing between
              // the rows. No completion ring is drawn here, because the fetched
              // GTC data carries no percentage to draw one from.
              return Container(
                margin: const EdgeInsets.only(bottom: plannerSpaceM),
                decoration: BoxDecoration(
                  color: colors.card,
                  border: Border.all(color: colors.hairline),
                  borderRadius: BorderRadius.circular(plannerCardRadius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        plannerSpaceL,
                        plannerSpaceL,
                        plannerSpaceL,
                        plannerSpaceXs,
                      ),
                      child: Text(
                        DateFormat.yMMMMEEEEd(
                          Localizations.localeOf(context).languageCode,
                        ).formatCapitalized(day.date),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                    for (var i = 0; i < tests.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.hairline,
                        ),
                      ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: plannerWash(
                              colors.lavender,
                              alpha: 0.18,
                            ),
                            borderRadius: BorderRadius.circular(
                              plannerChipRadius,
                            ),
                          ),
                          child: Center(
                            child: PhosphorIcon(
                              PhosphorIconsLight.calendarCheck,
                              color: colors.lavender,
                            ),
                          ),
                        ),
                        title: Text(
                          tests[i].name.isEmpty ? '—' : tests[i].name,
                        ),
                        subtitle: Text(tests[i].description),
                        onTap: () => onTestPressed(tests[i]),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            plannerSpaceL,
            0,
            plannerSpaceL,
            plannerSpaceM,
          ),
          child: Text(
            localization.gtcTestsDescription,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: plannerColorsOf(context).textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
