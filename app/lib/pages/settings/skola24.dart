import 'package:flow/api/storage/gtc/interval.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/cubits/school_year.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/helpers/color.dart';
import 'package:flow/helpers/date.dart';
import 'package:flow/helpers/event.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:settings_leap/settings_leap.dart';

import 'gtc_interval_label.dart';

/// The Skola24 section of the "GTC & GTG" settings page.
///
/// The section is built as a list of settings so that it can be appended to
/// the page of the GTC import, which shares the same tab.
List<SettingsLeapSetting<FlowSettings>> skola24Settings() => [
  SettingsLeapBoolSetting(
    id: 'skola24.enabled',
    displayName: (context) => AppLocalizations.of(context).skola24Enabled,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).skola24SettingsDescription,
    icon: PhosphorIconsLight.calendarBlank,
    read: (state) => state.skola24Enabled,
    write: (context, value) async {
      final cubit = context.read<Skola24Cubit>();
      final changed = await cubit.setEnabled(value);
      if (!changed && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).skola24SelectionRequired,
            ),
          ),
        );
      }
    },
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.class',
    displayName: (context) => AppLocalizations.of(context).skola24Class,
    icon: PhosphorIconsLight.listChecks,
    builder: (context, state) => BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, skola24State) {
        final value = skola24State.classCode.isEmpty
            ? AppLocalizations.of(context).skola24SelectClass
            : skola24State.classCode;
        return ListTile(
          leading: const PhosphorIcon(PhosphorIconsLight.listChecks),
          title: Text(AppLocalizations.of(context).skola24Class),
          subtitle: Text(value),
          trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
          onTap: () => _showClassPicker(context),
        );
      },
    ),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.personId',
    displayName: (context) => AppLocalizations.of(context).skola24PersonId,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).skola24PersonIdDescription,
    icon: PhosphorIconsLight.identificationCard,
    builder: (context, state) => BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, skola24State) => ListTile(
        leading: const PhosphorIcon(PhosphorIconsLight.identificationCard),
        title: Text(AppLocalizations.of(context).skola24PersonId),
        subtitle: Text(
          skola24State.personId.isEmpty
              ? AppLocalizations.of(context).skola24NoPersonId
              : skola24State.personId,
        ),
        trailing: skola24State.personId.isEmpty
            ? const PhosphorIcon(PhosphorIconsLight.caretRight)
            : IconButton(
                icon: const PhosphorIcon(PhosphorIconsLight.x),
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                onPressed: () => context.read<Skola24Cubit>().clearPersonId(),
              ),
        onTap: () => _showPersonIdPicker(context),
      ),
    ),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.interval',
    displayName: (context) => AppLocalizations.of(context).gtcInterval,
    icon: PhosphorIconsLight.clock,
    builder: (context, state) => BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, skola24State) => ListTile(
        leading: const PhosphorIcon(PhosphorIconsLight.clock),
        title: Text(AppLocalizations.of(context).gtcInterval),
        subtitle: Text(
          formatGtcInterval(
            AppLocalizations.of(context),
            skola24State.intervalMinutes,
          ),
        ),
        trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
        onTap: () => _showIntervalPicker(context),
      ),
    ),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.weeksAhead',
    displayName: (context) => AppLocalizations.of(context).skola24WeeksAhead,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).skola24WeeksAheadDescription,
    icon: PhosphorIconsLight.calendarBlank,
    builder: (context, state) => BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, skola24State) => ListTile(
        leading: const PhosphorIcon(PhosphorIconsLight.calendarBlank),
        title: Text(AppLocalizations.of(context).skola24WeeksAhead),
        subtitle: Text(
          AppLocalizations.of(context)
              .skola24WeeksAheadValue(skola24State.weeksAhead),
        ),
        trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
        onTap: () => _showWeeksPicker(context),
      ),
    ),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.weeksBehind',
    displayName: (context) => AppLocalizations.of(context).skola24WeeksBehind,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).skola24WeeksBehindDescription,
    icon: PhosphorIconsLight.calendarBlank,
    builder: (context, state) => BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, skola24State) => ListTile(
        leading: const PhosphorIcon(PhosphorIconsLight.calendarBlank),
        title: Text(AppLocalizations.of(context).skola24WeeksBehind),
        subtitle: Text(
          AppLocalizations.of(context)
              .skola24WeeksBehindValue(skola24State.weeksBehind),
        ),
        trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
        onTap: () => _showWeeksBehindPicker(context),
      ),
    ),
  ),
  SettingsLeapBoolSetting(
    id: 'skola24.importToCalendar',
    displayName: (context) =>
        AppLocalizations.of(context).skola24ImportToCalendar,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).skola24ImportToCalendarDescription,
    icon: PhosphorIconsLight.calendarPlus,
    read: (state) => state.skola24ImportToCalendar,
    write: (context, value) async {
      await context.read<SettingsCubit>().changeSkola24ImportToCalendar(value);
      if (!context.mounted) return;
      // The change only takes effect at the next synchronization, so the
      // timetable is refreshed once to make it immediate.
      await context.read<Skola24Cubit>().syncNow();
    },
  ),
  // The reminder setting is described in terms of lessons rather than of
  // imported events, because reminders now follow the timetable whether or not
  // it is installed as calendar items.
  SettingsLeapCustomSetting(
    id: 'skola24.alarmOffsets',
    displayName: (context) => AppLocalizations.of(context).skola24Reminders,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).skola24RemindersDescription,
    icon: PhosphorIconsLight.alarm,
    builder: (context, state) => BlocBuilder<SettingsCubit, FlowSettings>(
      builder: (context, settingsState) => ListTile(
        leading: const PhosphorIcon(PhosphorIconsLight.alarm),
        title: Text(AppLocalizations.of(context).skola24Reminders),
        subtitle: Text(
          _alarmOffsetsLabel(context, settingsState.skola24AlarmOffsets),
        ),
        trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
        onTap: () => _showAlarmOffsetsPicker(context),
      ),
    ),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.syncNow',
    displayName: (context) => AppLocalizations.of(context).skola24SyncNow,
    icon: PhosphorIconsLight.arrowClockwise,
    builder: (context, state) => BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, skola24State) => ListTile(
        leading: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
        title: Text(AppLocalizations.of(context).skola24SyncNow),
        subtitle: skola24State.syncing
            ? Text(AppLocalizations.of(context).gtcSyncInProgress)
            : null,
        trailing: skola24State.syncing
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : null,
        enabled: !skola24State.syncing && skola24State.currentScope.isNotEmpty,
        onTap: skola24State.syncing || skola24State.currentScope.isEmpty
            ? null
            : () => context.read<Skola24Cubit>().syncNow(),
      ),
    ),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.schoolYear',
    displayName: (context) => AppLocalizations.of(context).addSchoolYearEvents,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).addSchoolYearEventsDescription,
    icon: PhosphorIconsLight.calendarCheck,
    builder: (context, state) => BlocBuilder<SchoolYearCubit, SchoolYearState>(
      builder: (context, schoolYearState) {
        final localizations = AppLocalizations.of(context);
        final cubit = context.read<SchoolYearCubit>();
        return ListTile(
          leading: const PhosphorIcon(PhosphorIconsLight.calendarCheck),
          title: Text(localizations.addSchoolYearEvents),
          subtitle: Text(
            _schoolYearSubtitle(localizations, schoolYearState),
          ),
          trailing: schoolYearState.loading
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          enabled: !schoolYearState.loading,
          onTap: schoolYearState.loading
              ? null
              : () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await cubit.addEvents(
                    startName: localizations.schoolYearEventStart,
                    endName: localizations.schoolYearEventEnd,
                  );
                  if (!context.mounted) return;
                  final error = schoolYearState.error;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(error ?? localizations.schoolYearAdded),
                    ),
                  );
                },
        );
      },
    ),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.status',
    displayName: (context) => AppLocalizations.of(context).skola24Settings,
    builder: (context, state) => BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, skola24State) => _Skola24Status(state: skola24State),
    ),
  ),
  SettingsLeapBoolSetting(
    id: 'skola24.useScheduleColors',
    displayName: (context) => AppLocalizations.of(context).useScheduleColors,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).useScheduleColorsDescription,
    icon: PhosphorIconsLight.palette,
    read: (state) => state.useScheduleColors,
    write: (context, value) =>
        context.read<SettingsCubit>().changeUseScheduleColors(value),
  ),
  SettingsLeapCustomSetting(
    id: 'skola24.lessonColor',
    displayName: (context) => AppLocalizations.of(context).lessonColor,
    descriptionBuilder: (context) =>
        AppLocalizations.of(context).lessonColorDescription,
    icon: PhosphorIconsLight.palette,
    builder: (context, state) => BlocBuilder<SettingsCubit, FlowSettings>(
      builder: (context, settingsState) {
        final color =
            parseCalendarItemColor(settingsState.lessonColor) ??
            resolveCategoryColor(
              CalendarItemCategory.lesson,
              lessonColor: settingsState.lessonColor,
              examColor: '',
            );
        return ListTile(
          leading: PhosphorIcon(PhosphorIconsLight.palette, color: color),
          title: Text(AppLocalizations.of(context).lessonColor),
          subtitle: Text(
            settingsState.lessonColor.isEmpty
                ? AppLocalizations.of(context).categoryLesson
                : settingsState.lessonColor,
          ),
          trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
          onTap: () => _showLessonColorPicker(context, settingsState),
        );
      },
    ),
  ),
];

/// Picks the colour lessons are shown in when they do not keep the colour of
/// their subject.
Future<void> _showLessonColorPicker(
  BuildContext context,
  FlowSettings settings,
) async {
  final selected = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _LessonColorSheet(initial: settings.lessonColor),
  );
  if (selected == null) return;
  if (!context.mounted) return;
  await context.read<SettingsCubit>().changeLessonColor(selected);
}

Future<void> _showClassPicker(BuildContext context) async {
  final cubit = context.read<Skola24Cubit>();
  await cubit.loadClasses();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.8,
      child: const _Skola24ClassPicker(),
    ),
  );
}

Future<void> _showPersonIdPicker(BuildContext context) async {
  final cubit = context.read<Skola24Cubit>();
  final selected = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _Skola24PersonIdPicker(initialId: cubit.state.personId),
  );
  if (selected != null) await cubit.setPersonId(selected);
}

Future<void> _showIntervalPicker(BuildContext context) async {
  final cubit = context.read<Skola24Cubit>();
  final selected = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _Skola24IntervalPicker(initialMinutes: cubit.state.intervalMinutes),
  );
  if (selected != null) await cubit.setInterval(selected);
}

Future<void> _showWeeksPicker(BuildContext context) async {
  final cubit = context.read<Skola24Cubit>();
  final selected = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _Skola24WeeksPicker(initialWeeks: cubit.state.weeksAhead),
  );
  if (selected != null) await cubit.setWeeksAhead(selected);
}

Future<void> _showWeeksBehindPicker(BuildContext context) async {
  final cubit = context.read<Skola24Cubit>();
  final selected = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _Skola24WeeksBehindPicker(initialWeeks: cubit.state.weeksBehind),
  );
  if (selected != null) await cubit.setWeeksBehind(selected);
}

String _alarmOffsetsLabel(BuildContext context, List<int> offsets) {
  final localization = AppLocalizations.of(context);
  if (offsets.isEmpty) return localization.noReminders;
  return offsets
      .map((minutes) {
        if (minutes % 1440 == 0) {
          return localization.gtcIntervalDays(minutes ~/ 1440);
        }
        if (minutes % 60 == 0) {
          return localization.gtcIntervalHours(minutes ~/ 60);
        }
        return localization.gtcIntervalMinutes(minutes);
      })
      .join(', ');
}

Future<void> _showAlarmOffsetsPicker(BuildContext context) async {
  final settingsCubit = context.read<SettingsCubit>();
  final selected = await showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _Skola24AlarmOffsetsPicker(
      initialOffsets: settingsCubit.state.skola24AlarmOffsets,
    ),
  );
  if (selected != null) {
    await settingsCubit.changeSkola24AlarmOffsets(selected);
  }
}

final class _Skola24AlarmOffsetsPicker extends StatefulWidget {
  const _Skola24AlarmOffsetsPicker({required this.initialOffsets});

  final List<int> initialOffsets;

  @override
  State<_Skola24AlarmOffsetsPicker> createState() =>
      _Skola24AlarmOffsetsPickerState();
}

final class _Skola24AlarmOffsetsPickerState
    extends State<_Skola24AlarmOffsetsPicker> {
  late final Set<int> _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialOffsets.toSet();
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          plannerSpaceL,
          0,
          plannerSpaceL,
          plannerSpaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localization.skola24Reminders,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceXs),
            Text(
              localization.skola24RemindersDescription,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: plannerColorsOf(context).textMuted,
              ),
            ),
            const SizedBox(height: plannerSpaceM),
            for (final minutes in const [5, 10, 15, 30, 60, 120, 1440, 10080])
              CheckboxListTile(
                value: _selected.contains(minutes),
                title: Text(_alarmOffsetsLabel(context, [minutes])),
                onChanged: (value) => setState(() {
                  if (value ?? false) {
                    _selected.add(minutes);
                  } else {
                    _selected.remove(minutes);
                  }
                }),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_selected.toList()),
              child: Text(localization.save),
            ),
          ],
        ),
      ),
    );
  }
}

final class _Skola24ClassPicker extends StatefulWidget {
  const _Skola24ClassPicker();

  @override
  State<_Skola24ClassPicker> createState() => _Skola24ClassPickerState();
}

final class _Skola24ClassPickerState extends State<_Skola24ClassPicker> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, state) {
        final query = _query.trim().toLowerCase();
        final classes = state.classes
            .where(
              (item) =>
                  query.isEmpty || item.groupName.toLowerCase().contains(query),
            )
            .toList(growable: false);
        final localization = AppLocalizations.of(context);

        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: localization.gtcClassSearchHint,
                    prefixIcon: const PhosphorIcon(
                      PhosphorIconsLight.magnifyingGlass,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const PhosphorIcon(PhosphorIconsLight.x),
                            tooltip: MaterialLocalizations.of(context)
                                .deleteButtonTooltip,
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              if (state.loadingClasses)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.classListError != null)
                Expanded(
                  child: _ClassListError(
                    message: state.classListError!,
                    onRetry: () =>
                        context.read<Skola24Cubit>().loadClasses(refresh: true),
                  ),
                )
              else if (classes.isEmpty)
                Expanded(child: Center(child: Text(localization.gtcNoClasses)))
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: classes.length,
                    itemBuilder: (context, index) {
                      final item = classes[index];
                      final selected = item.groupName == state.classCode;
                      return ListTile(
                        title: Text(item.groupName),
                        selected: selected,
                        trailing: selected
                            ? const PhosphorIcon(PhosphorIconsLight.check)
                            : null,
                        onTap: () {
                          context.read<Skola24Cubit>().setClass(item.groupName);
                          Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _ClassListError extends StatelessWidget {
  const _ClassListError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PhosphorIcon(PhosphorIconsLight.warningCircle, size: 32),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
              label: Text(AppLocalizations.of(context).refresh),
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

final class _Skola24PersonIdPicker extends StatefulWidget {
  const _Skola24PersonIdPicker({required this.initialId});

  final String initialId;

  @override
  State<_Skola24PersonIdPicker> createState() => _Skola24PersonIdPickerState();
}

final class _Skola24PersonIdPickerState extends State<_Skola24PersonIdPicker> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialId);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: plannerSpaceL,
          right: plannerSpaceL,
          bottom: MediaQuery.viewInsetsOf(context).bottom + plannerSpaceXl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localization.skola24PersonId,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceXs),
            Text(
              localization.skola24PersonIdDescription,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: plannerColorsOf(context).textMuted,
              ),
            ),
            const SizedBox(height: plannerSpaceM),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: localization.skola24PersonId,
                hintText: localization.skola24PersonIdHint,
              ),
              onSubmitted: (value) => _save(),
            ),
            const SizedBox(height: plannerSpaceM),
            FilledButton(onPressed: _save, child: Text(localization.save)),
          ],
        ),
      ),
    );
  }

  void _save() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).skola24NoPersonId)),
      );
      return;
    }
    Navigator.of(context).pop(value);
  }
}

final class _Skola24IntervalPicker extends StatefulWidget {
  const _Skola24IntervalPicker({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_Skola24IntervalPicker> createState() => _Skola24IntervalPickerState();
}

final class _Skola24IntervalPickerState extends State<_Skola24IntervalPicker> {
  late final TextEditingController _amountController;
  late GtcIntervalUnit _unit;

  @override
  void initState() {
    super.initState();
    final (amount, unit) = GtcInterval.partsFor(widget.initialMinutes);
    _amountController = TextEditingController(text: '$amount');
    _unit = unit;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          plannerSpaceL,
          0,
          plannerSpaceL,
          plannerSpaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localization.gtcInterval,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceM),
            for (final minutes in GtcInterval.presets.keys)
              ListTile(
                title: Text(formatGtcInterval(localization, minutes)),
                trailing: minutes == widget.initialMinutes
                    ? const PhosphorIcon(PhosphorIconsLight.check)
                    : null,
                onTap: () => Navigator.of(context).pop(minutes),
              ),
            const Divider(),
            Text(
              localization.gtcCustomInterval,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceM),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: localization.gtcCustomInterval,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: plannerSpaceM),
                Expanded(
                  child: DropdownButtonFormField<GtcIntervalUnit>(
                    initialValue: _unit,
                    decoration: InputDecoration(
                      labelText: localization.gtcInterval,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: GtcIntervalUnit.minutes,
                        child: Text(localization.gtcIntervalMinutes(2)),
                      ),
                      DropdownMenuItem(
                        value: GtcIntervalUnit.hours,
                        child: Text(localization.gtcIntervalHours(2)),
                      ),
                      DropdownMenuItem(
                        value: GtcIntervalUnit.days,
                        child: Text(localization.gtcIntervalDays(2)),
                      ),
                      DropdownMenuItem(
                        value: GtcIntervalUnit.weeks,
                        child: Text(localization.gtcIntervalWeeks(2)),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _unit = value);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: plannerSpaceM),
            FilledButton(
              onPressed: _saveCustom,
              child: Text(localization.save),
            ),
          ],
        ),
      ),
    );
  }

  void _saveCustom() {
    final amount = int.tryParse(_amountController.text);
    final minutes = amount == null
        ? null
        : GtcInterval.tryFromParts(amount, _unit);
    if (minutes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).gtcInvalidInterval),
        ),
      );
      return;
    }
    Navigator.of(context).pop(minutes);
  }
}

final class _Skola24WeeksPicker extends StatelessWidget {
  const _Skola24WeeksPicker({required this.initialWeeks});

  final int initialWeeks;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          plannerSpaceL,
          0,
          plannerSpaceL,
          plannerSpaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localization.skola24WeeksAhead,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceXs),
            Text(
              localization.skola24WeeksAheadDescription,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: plannerColorsOf(context).textMuted,
              ),
            ),
            const SizedBox(height: plannerSpaceM),
            for (final weeks in const [0, 1, 2, 4, 6, 8, 12])
              ListTile(
                title: Text(localization.skola24WeeksAheadValue(weeks)),
                trailing: weeks == initialWeeks
                    ? const PhosphorIcon(PhosphorIconsLight.check)
                    : null,
                onTap: () => Navigator.of(context).pop(weeks),
              ),
          ],
        ),
      ),
    );
  }
}

final class _Skola24WeeksBehindPicker extends StatelessWidget {
  const _Skola24WeeksBehindPicker({required this.initialWeeks});

  final int initialWeeks;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          plannerSpaceL,
          0,
          plannerSpaceL,
          plannerSpaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localization.skola24WeeksBehind,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceXs),
            Text(
              localization.skola24WeeksBehindDescription,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: plannerColorsOf(context).textMuted,
              ),
            ),
            const SizedBox(height: plannerSpaceM),
            for (final weeks in const [0, 1, 2, 4])
              ListTile(
                title: Text(localization.skola24WeeksBehindValue(weeks)),
                trailing: weeks == initialWeeks
                    ? const PhosphorIcon(PhosphorIconsLight.check)
                    : null,
                onTap: () => Navigator.of(context).pop(weeks),
              ),
          ],
        ),
      ),
    );
  }
}

final class _Skola24Status extends StatelessWidget {
  const _Skola24Status({required this.state});

  final Skola24State state;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final syncState = state.syncState;
    final activeScope = syncState?.activeScope;
    final selectedScope = state.currentScope;
    final messages = <String>[];

    if (!state.enabled) {
      messages.add(localization.skola24Disabled);
    }
    if (selectedScope.isNotEmpty) {
      messages.add(localization.skola24SelectedSelection(selectedScope));
    }
    if (activeScope != null && activeScope.isNotEmpty) {
      messages.add(localization.skola24ActiveSelection(activeScope));
    }
    if (selectedScope.isNotEmpty &&
        activeScope != null &&
        activeScope.isNotEmpty &&
        selectedScope != activeScope) {
      messages.add(
        localization.skola24PendingSelection(selectedScope, activeScope),
      );
    }

    final lastSuccess = syncState?.lastSuccessDate;
    messages.add(
      lastSuccess == null
          ? localization.skola24NeverSynchronized
          : localization.gtcLastSuccessful(_formatDate(context, lastSuccess)),
    );

    final nextRetry = syncState?.nextRetryDate;
    if (nextRetry != null) {
      messages.add(localization.gtcNextRetry(_formatDate(context, nextRetry)));
    }

    final error = state.syncError ?? syncState?.lastError;
    if (error != null && error.isNotEmpty) {
      messages.add(
        localization.skola24SyncFailed(_localizeError(context, error)),
      );
      messages.add(localization.gtcPreviousEntriesRetained);
    }

    return ListTile(
      leading: const PhosphorIcon(PhosphorIconsLight.info),
      title: Text(localization.skola24Settings),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: plannerSpaceS),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final message in messages)
              Padding(
                padding: const EdgeInsets.only(bottom: plannerSpaceXs),
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: plannerColorsOf(context).textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(BuildContext context, DateTime value) {
  final locale = Localizations.localeOf(context).toString();
  return DateFormat.yMd(locale)
      .add_Hm()
      .formatCapitalized(value.toLocal());
}

/// Translates the fixed messages the import cubit reports into the active
/// language. Anything else is passed through untouched, because it may be an
/// upstream error that only exists in the language Skola24 answered in.
String _localizeError(BuildContext context, String message) {
  final localization = AppLocalizations.of(context);
  return switch (message) {
    'Choose a class or enter an ID first.' =>
      localization.skola24ChooseClassFirst,
    'The selected class is no longer offered by the school.' =>
      localization.skola24ClassNoLongerOffered,
    _ => message,
  };
}

/// Picks the colour lessons are shown in when they do not keep the colour of
/// their subject.
///
/// The first swatch clears the choice, so lessons use the built-in colour of
/// their category.
final class _LessonColorSheet extends StatelessWidget {
  const _LessonColorSheet({required this.initial});

  final String initial;

  static const _palette = <String>[
    '#3F51B5',
    '#2196F3',
    '#009688',
    '#4CAF50',
    '#8BC34A',
    '#CDDC39',
    '#FFC107',
    '#FF9800',
    '#FF5722',
    '#F44336',
    '#E91E63',
    '#9C27B0',
    '#673AB7',
    '#795548',
    '#607D8B',
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          plannerSpaceL,
          0,
          plannerSpaceL,
          plannerSpaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppLocalizations.of(context).lessonColor,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceXs),
            Text(
              AppLocalizations.of(context).lessonColorDescription,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: plannerColorsOf(context).textMuted,
              ),
            ),
            const SizedBox(height: plannerSpaceM),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _LessonColorSwatch(
                  color: resolveCategoryColor(
                    CalendarItemCategory.lesson,
                    lessonColor: '',
                    examColor: '',
                  ),
                  label: AppLocalizations.of(context).categoryLesson,
                  selected: initial.isEmpty,
                  onTap: () => Navigator.of(context).pop(''),
                ),
                for (final hex in _palette)
                  _LessonColorSwatch(
                    color: parseCalendarItemColor(hex)!,
                    label: hex,
                    selected: initial == hex,
                    onTap: () => Navigator.of(context).pop(hex),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final class _LessonColorSwatch extends StatelessWidget {
  const _LessonColorSwatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? plannerColorsOf(context).text
                  : plannerColorsOf(context).hairline,
              width: selected ? 3 : 1,
            ),
          ),
          child: selected
              ? PhosphorIcon(
                  PhosphorIconsLight.check,
                  color: onColorFor(color),
                )
              : null,
        ),
      ),
    );
  }
}

/// What the school-year tile shows under its title.
///
/// The state carries a derived year, a failure, or a flag that the write is
/// done, and the user should be able to tell the three apart at a glance.
String _schoolYearSubtitle(AppLocalizations localizations, SchoolYearState state) {
  if (state.loading) return localizations.gtcSyncInProgress;
  final error = state.error;
  if (error != null) return error;
  if (state.written) return localizations.schoolYearAdded;
  if (state.year.isEmpty) return localizations.schoolYearNoTimetable;
  final starts = localizations.schoolYearStarts(DateFormat.yMd().format(state.year.start));
  final ends = localizations.schoolYearEnds(DateFormat.yMd().format(state.year.end));
  return '$starts. $ends.';
}
