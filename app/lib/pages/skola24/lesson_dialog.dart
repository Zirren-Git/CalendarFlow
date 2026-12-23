import 'package:flow/helpers/date.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../cubits/settings.dart';
import '../../models/school_task.dart';
import '../tasks/page.dart';

/// Details of one lesson, with the choice to show or hide it.
///
/// Skola24 publishes a class's whole timetable, so two subjects can claim the
/// same slot for different groups. This is where the user says which of the
/// overlapping ones they care about: hiding a lesson takes it out of the
/// schedule tab, and the choice is remembered so it survives a re-fetch and a
/// restart.
class Skola24LessonDialog extends StatelessWidget {
  const Skola24LessonDialog({
    super.key,
    required this.lesson,
    required this.isHidden,
    required this.isPreferred,
    required this.isNotified,
    this.overlappingLessons = const [],
  });

  final Skola24ScheduleLesson lesson;

  /// Whether this lesson is currently hidden.
  final bool isHidden;

  /// Whether this lesson currently wins its overlaps.
  final bool isPreferred;

  /// Whether this lesson currently raises a reminder.
  ///
  /// False only means "not the one you picked" while the choice is empty, so
  /// the label explains what switching it on will do. See the empty-set rule
  /// in [FlowSettings.skola24NotifiedLessons].
  final bool isNotified;

  /// The other lessons whose time overlaps this one.
  ///
  /// Only used to say how many would be affected, so the "Only this lesson"
  /// choice reads as what it does rather than as a guess about the timetable.
  /// When it is empty the choice is not offered at all, because there is
  /// nothing for it to decide between.
  final List<Skola24ScheduleLesson> overlappingLessons;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = plannerColorsOf(context);
    final settingsCubit = context.watch<SettingsCubit>();
    final locale = Localizations.localeOf(context).languageCode;
    // An empty choice reminds every lesson, so the lesson being whispered to
    // now is the one that stops it; once anything is chosen, only the chosen
    // ones are on and the label says which situation this lesson is in.
    final choiceIsEmpty = settingsCubit.state.skola24NotifiedLessons.isEmpty;

    return ResponsiveAlertDialog(
      title: Text(lesson.name.isEmpty ? '—' : lesson.name),
      constraints: const BoxConstraints(maxWidth: LeapBreakpoints.compact),
      content: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            leading: PhosphorIcon(PhosphorIconsLight.clock),
            title: Text(
              '${DateFormat.Hm(locale).format(lesson.start)} – '
              '${DateFormat.Hm(locale).format(lesson.end)}',
            ),
          ),
          ListTile(
            leading: PhosphorIcon(PhosphorIconsLight.calendar),
            title: Text(
              DateFormat.yMMMMEEEEd(locale).formatCapitalized(lesson.start),
            ),
          ),
          if (lesson.location.isNotEmpty)
            ListTile(
              leading: PhosphorIcon(PhosphorIconsLight.mapPin),
              title: Text(lesson.location),
            ),
          if (lesson.description.isNotEmpty)
            ListTile(
              leading: PhosphorIcon(PhosphorIconsLight.note),
              title: Text(lesson.description),
            ),
          Divider(height: 1, thickness: 1, color: colors.hairline),
          ListTile(
            leading: PhosphorIcon(
              isHidden ? PhosphorIconsLight.eye : PhosphorIconsLight.eyeSlash,
            ),
            title: Text(
              isHidden ? localization.showLesson : localization.hideLesson,
            ),
            subtitle: Text(
              isHidden
                  ? localization.hiddenLessonRestoreHint
                  : localization.hideLessonHint,
            ),
            onTap: () {
              final hidden = Set<String>.of(
                settingsCubit.state.skola24HiddenLessons,
              );
              if (isHidden) {
                hidden.remove(lesson.lessonGuid);
              } else {
                hidden.add(lesson.lessonGuid);
              }
              settingsCubit.changeSkola24HiddenLessons(hidden.toList());
              Navigator.of(context).pop();
            },
          ),
          // A lesson that is hidden is the one the user does not follow, so saying
          // "only this lesson" would say nothing. The reminder goes the other
          // way: a hidden lesson also stops raising one.
          //
          // The choice is only offered when something actually overlaps,
          // because with a clear timetable there is nothing to decide between
          // and the button would be a promise the timetable never asks for.
          if (!isHidden && overlappingLessons.isNotEmpty)
            ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.star),
              title: Text(
                isPreferred
                    ? localization.stopPreferringLesson
                    : localization.preferLesson,
              ),
              subtitle: Text(
                isPreferred
                    ? localization.preferringLessonHint
                    : localization.preferLessonHint,
              ),
              // How many lessons this affects, so the choice is a decision
              // rather than a mystery. The name is the one the user recognises
              // from the timetable, so the count alone would not say which.
              trailing: Text(
                '${overlappingLessons.length}',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.textMuted,
                ),
              ),
              onTap: () {
                final preferred = Set<String>.of(
                  settingsCubit.state.skola24PreferredLessons,
                );
                if (isPreferred) {
                  preferred.remove(lesson.lessonGuid);
                } else {
                  preferred.add(lesson.lessonGuid);
                }
                settingsCubit.changeSkola24PreferredLessons(preferred.toList());
                Navigator.of(context).pop();
              },
            ),
          ListTile(
            leading: const PhosphorIcon(PhosphorIconsLight.plusCircle),
            title: Text(localization.addTask),
            subtitle: Text(lesson.name),
            onTap: () {
              Navigator.of(context).pop();
              showTaskEditor(
                context,
                linkKind: SchoolLinkKind.lesson,
                linkId: lesson.lessonGuid,
                linkTitle: lesson.name,
              );
            },
          ),
          // The reminder is a choice about the lesson rather than about one
          // of its occurrences, so the toggle lives beside the lesson's other
          // choices and is remembered by the same upstream guid.
          ListTile(
            leading: PhosphorIcon(
              isNotified
                  ? PhosphorIconsLight.bellRinging
                  : PhosphorIconsLight.bellSlash,
            ),
            title: Text(
              isNotified ? localization.muteLesson : localization.notifyLesson,
            ),
            subtitle: Text(
              isNotified
                  ? (choiceIsEmpty
                        ? localization.muteOnlyChosen
                        : localization.muteLessonHint)
                  : (choiceIsEmpty
                        ? localization.notifyOnlyChosenHint
                        : localization.notifyLessonHint),
            ),
            onTap: () {
              final notified = Set<String>.of(
                settingsCubit.state.skola24NotifiedLessons,
              );
              if (isNotified) {
                notified.remove(lesson.lessonGuid);
              } else {
                notified.add(lesson.lessonGuid);
              }
              settingsCubit.changeSkola24NotifiedLessons(notified.toList());
              Navigator.of(context).pop();
            },
          ),
          Divider(height: 1, thickness: 1, color: colors.hairline),
          if (lesson.color != null && lesson.color!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                plannerSpaceL,
                plannerSpaceXs,
                plannerSpaceL,
                plannerSpaceM,
              ),
              child: Row(
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      // The subject's stable accent: the swatch shows the
                      // same colour the lesson wears in the schedule.
                      color: plannerAccentFor(lesson.name, colors),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: plannerSpaceS),
                  Text(
                    lesson.color!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localization.close),
        ),
      ],
    );
  }
}
