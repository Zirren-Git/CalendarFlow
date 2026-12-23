import 'package:collection/collection.dart';
import 'package:flow/api/storage/gtc/interval.dart';
import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/helpers/date.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:settings_leap/settings_leap.dart';

import 'gtc_interval_label.dart';
import 'home.dart';
import 'skola24.dart';

/// The settings of the GTC import, under the "GTC & GTG" page.
///
/// The tests tab is offered here rather than under its own page, because it is
/// the same import: turning the tab on does not fetch anything new, it only
/// gives the tests a place of their own besides the calendar.
final gtcSettingsPage = SettingsLeapPage<FlowSettings>(
  displayName: (context) => AppLocalizations.of(context).gtcSettings,
  descriptionBuilder: (context) =>
      AppLocalizations.of(context).gtcSettingsDescription,
  icon: PhosphorIconsLight.calendarBlank,
  appBarBuilder: flowSettingsAppBar,
  sections: {
    // Where the tests are read: inside the calendar, or also on a tab of their
    // own. This comes first because it decides how much of the rest is used.
    'testsTab': SettingsLeapSection(
      displayName: (context) => AppLocalizations.of(context).gtcTestsTitle,
      descriptionBuilder: (context) =>
          AppLocalizations.of(context).gtcTestsTabDescription,
      settings: [
        SettingsLeapBoolSetting(
          id: 'testsTab',
          displayName: (context) => AppLocalizations.of(context).gtcTestsTab,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).gtcTestsTabDescription,
          icon: PhosphorIconsLight.calendarCheck,
          read: (state) => state.gtcTestsTab,
          // Opening the tab takes the tests out of the calendar as well, so
          // the choice carries its consequence rather than leaving the old
          // copies sitting in the calendar until the next sync.
          write: (context, value) => context
              .read<SettingsCubit>()
              .changeGtcTestsTabOwningCalendar(value),
        ),
        SettingsLeapBoolSetting(
          id: 'importToCalendar',
          displayName: (context) =>
              AppLocalizations.of(context).gtcImportToCalendar,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).gtcImportToCalendarDescription,
          icon: PhosphorIconsLight.calendarBlank,
          read: (state) => state.gtcImportToCalendar,
          write: (context, value) => context
              .read<SettingsCubit>()
              .changeGtcImportToCalendar(value),
        ),
        SettingsLeapBoolSetting(
          id: 'showPastTests',
          displayName: (context) =>
              AppLocalizations.of(context).gtcShowPastTests,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).gtcShowPastTestsDescription,
          icon: PhosphorIconsLight.arrowLeft,
          read: (state) => state.gtcShowPastTests,
          write: (context, value) =>
              context.read<SettingsCubit>().changeGtcShowPastTests(value),
        ),
      ],
    ),
    // The two imports live under the names of the categories they fill, so
    // the settings and the calendar use the same words.
    'schedule': SettingsLeapSection(
      displayName: (context) => AppLocalizations.of(context).categoryExam,
      descriptionBuilder: (context) =>
          AppLocalizations.of(context).gtcSettingsDescription,
      settings: [
        SettingsLeapBoolSetting(
          id: 'enabled',
          displayName: (context) => AppLocalizations.of(context).gtcEnabled,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).gtcSettingsDescription,
          icon: PhosphorIconsLight.calendarBlank,
          read: (state) => state.gtcEnabled,
          write: (context, value) async {
            final cubit = context.read<GtcCubit>();
            final changed = await cubit.setEnabled(value);
            if (!changed && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppLocalizations.of(context).gtcClassRequired),
                ),
              );
            }
          },
        ),
        SettingsLeapCustomSetting(
          id: 'class',
          displayName: (context) => AppLocalizations.of(context).gtcClass,
          icon: PhosphorIconsLight.listChecks,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) {
              final selected = gtcState.classes
                  .where((item) => item.code == gtcState.selectedClassCode)
                  .firstOrNull;
              final value = selected?.displayName.isNotEmpty == true
                  ? selected!.displayName
                  : gtcState.selectedClassCode;
              return ListTile(
                leading: const PhosphorIcon(PhosphorIconsLight.listChecks),
                title: Text(AppLocalizations.of(context).gtcClass),
                subtitle: Text(
                  value.isEmpty
                      ? AppLocalizations.of(context).gtcSelectClass
                      : value,
                ),
                trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
                onTap: () => _showClassPicker(context),
              );
            },
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'interval',
          displayName: (context) => AppLocalizations.of(context).gtcInterval,
          icon: PhosphorIconsLight.clock,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) => ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.clock),
              title: Text(AppLocalizations.of(context).gtcInterval),
              subtitle: Text(_intervalLabel(context, gtcState.intervalMinutes)),
              trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
              onTap: () => _showIntervalPicker(context),
            ),
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'alarmOffsets',
          displayName: (context) =>
              AppLocalizations.of(context).alarmsForImportedEvents,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).alarmsForImportedEventsDescription,
          icon: PhosphorIconsLight.alarm,
          builder: (context, state) => BlocBuilder<SettingsCubit, FlowSettings>(
            builder: (context, settingsState) => ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.alarm),
              title: Text(AppLocalizations.of(context).alarmsForImportedEvents),
              subtitle: Text(
                _alarmOffsetsLabel(context, settingsState.gtcAlarmOffsets),
              ),
              trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
              onTap: () => _showAlarmOffsetsPicker(context),
            ),
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'alarmTime',
          displayName: (context) => AppLocalizations.of(context).gtcAlarmTime,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).gtcAlarmTimeDescription,
          icon: PhosphorIconsLight.clock,
          builder: (context, state) => BlocBuilder<SettingsCubit, FlowSettings>(
            builder: (context, settingsState) => ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.clock),
              title: Text(AppLocalizations.of(context).gtcAlarmTime),
              subtitle: Text(
                _alarmTimesLabel(context, settingsState.gtcAlarmTimes),
              ),
              trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
              onTap: () => _showAlarmTimesPicker(context),
            ),
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'syncNow',
          displayName: (context) => AppLocalizations.of(context).gtcSyncNow,
          icon: PhosphorIconsLight.arrowClockwise,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) => ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
              title: Text(AppLocalizations.of(context).gtcSyncNow),
              subtitle: gtcState.syncing
                  ? Text(AppLocalizations.of(context).gtcSyncInProgress)
                  : null,
              trailing: gtcState.syncing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              enabled:
                  !gtcState.syncing && gtcState.selectedClassCode.isNotEmpty,
              onTap: gtcState.syncing || gtcState.selectedClassCode.isEmpty
                  ? null
                  : () => context.read<GtcCubit>().syncNow(),
            ),
          ),
        ),
      ],
    ),
    'status': SettingsLeapSection(
      settings: [
        SettingsLeapCustomSetting(
          id: 'status',
          displayName: (context) => AppLocalizations.of(context).gtcSettings,
          builder: (context, state) => BlocBuilder<GtcCubit, GtcState>(
            builder: (context, gtcState) => _GtcStatus(gtcState: gtcState),
          ),
        ),
      ],
    ),
    'skola24': SettingsLeapSection(
      displayName: (context) => AppLocalizations.of(context).categoryLesson,
      descriptionBuilder: (context) =>
          AppLocalizations.of(context).skola24SettingsDescription,
      settings: skola24Settings(),
    ),
  },
);

Future<void> _showClassPicker(BuildContext context) async {
  final cubit = context.read<GtcCubit>();
  await cubit.loadClasses();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        FractionallySizedBox(heightFactor: 0.8, child: const _GtcClassPicker()),
  );
}

Future<void> _showIntervalPicker(BuildContext context) async {
  final cubit = context.read<GtcCubit>();
  final selected = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        _GtcIntervalPicker(initialMinutes: cubit.state.intervalMinutes),
  );
  if (selected != null) await cubit.setInterval(selected);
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
    builder: (context) => _GtcAlarmOffsetsPicker(
      initialOffsets: settingsCubit.state.gtcAlarmOffsets,
    ),
  );
  if (selected != null) {
    await settingsCubit.changeGtcAlarmOffsets(selected);
  }
}

final class _GtcAlarmOffsetsPicker extends StatefulWidget {
  const _GtcAlarmOffsetsPicker({required this.initialOffsets});

  final List<int> initialOffsets;

  @override
  State<_GtcAlarmOffsetsPicker> createState() => _GtcAlarmOffsetsPickerState();
}

final class _GtcAlarmOffsetsPickerState extends State<_GtcAlarmOffsetsPicker> {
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
              localization.alarmsForImportedEvents,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceXs),
            Text(
              localization.alarmsForImportedEventsDescription,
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
            const SizedBox(height: plannerSpaceM),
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

String _intervalLabel(BuildContext context, int minutes) =>
    formatGtcInterval(AppLocalizations.of(context), minutes);

/// A minute of the day written the way the user reads a clock.
String _minuteOfDayLabel(BuildContext context, int minuteOfDay) {
  final date = DateTime(2026, 1, 1, minuteOfDay ~/ 60, minuteOfDay % 60);
  return DateFormat.Hm(
    Localizations.localeOf(context).languageCode,
  ).format(date);
}

/// The seven times, or one line when every day rings at the same hour.
String _alarmTimesLabel(BuildContext context, List<int> times) {
  final localizations = AppLocalizations.of(context);
  final distinct = times.toSet();
  if (distinct.length == 1) {
    return localizations.gtcAlarmTimeEveryDay(
      _minuteOfDayLabel(context, times.first),
    );
  }
  final monday = DateTime(2026, 1, 5);
  final locale = Localizations.localeOf(context).languageCode;
  final parts = <String>[
    for (var day = 0; day < 7; day++)
      '${DateFormat.E(locale).format(monday.add(Duration(days: day)))} '
      '${_minuteOfDayLabel(context, times[day])}',
  ];
  return parts.join(', ');
}

Future<void> _showAlarmTimesPicker(BuildContext context) async {
  final settingsCubit = context.read<SettingsCubit>();
  final localizations = AppLocalizations.of(context);
  final selected = await showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _AlarmTimesPicker(
      initialTimes: settingsCubit.state.gtcAlarmTimes,
      locale: Localizations.localeOf(context).languageCode,
      everyDayLabel: (time) =>
          localizations.gtcAlarmTimeEveryDay(_minuteOfDayLabel(context, time)),
    ),
  );
  if (selected == null) return;
  // The sheet returns the seven times it settled on, Monday first, so a day the
  // user left alone keeps the value it already had.
  for (var weekday = 1; weekday <= 7; weekday++) {
    await settingsCubit.changeGtcAlarmTime(weekday, selected[weekday - 1]);
  }
}

final class _GtcClassPicker extends StatefulWidget {
  const _GtcClassPicker();

  @override
  State<_GtcClassPicker> createState() => _GtcClassPickerState();
}

final class _GtcClassPickerState extends State<_GtcClassPicker> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GtcCubit, GtcState>(
      builder: (context, state) {
        final query = _query.trim().toLowerCase();
        final classes = state.classes
            .where(
              (item) =>
                  query.isEmpty ||
                  item.code.toLowerCase().contains(query) ||
                  item.displayName.toLowerCase().contains(query),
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
                        context.read<GtcCubit>().loadClasses(refresh: true),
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
                      final selected = item.code == state.selectedClassCode;
                      return ListTile(
                        title: Text(item.displayName),
                        selected: selected,
                        trailing: selected
                            ? const PhosphorIcon(PhosphorIconsLight.check)
                            : null,
                        onTap: () {
                          context.read<GtcCubit>().setClass(item.code);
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

final class _GtcIntervalPicker extends StatefulWidget {
  const _GtcIntervalPicker({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_GtcIntervalPicker> createState() => _GtcIntervalPickerState();
}

final class _GtcIntervalPickerState extends State<_GtcIntervalPicker> {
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
                title: Text(_intervalLabel(context, minutes)),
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

final class _GtcStatus extends StatelessWidget {
  const _GtcStatus({required this.gtcState});

  final GtcState gtcState;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final syncState = gtcState.syncState;
    final activeClass = syncState?.activeScope;
    final selectedClass = gtcState.selectedClassCode;
    final messages = <String>[];

    if (!gtcState.enabled) {
      messages.add(localization.gtcDisabled);
    }
    if (selectedClass.isNotEmpty) {
      messages.add(localization.gtcSelectedClass(selectedClass));
    }
    if (activeClass != null && activeClass.isNotEmpty) {
      messages.add(localization.gtcActiveClass(activeClass));
    }
    if (selectedClass.isNotEmpty &&
        activeClass != null &&
        activeClass.isNotEmpty &&
        selectedClass != activeClass) {
      messages.add(localization.gtcPendingClass(selectedClass, activeClass));
    }

    final lastSuccess = syncState?.lastSuccessDate;
    messages.add(
      lastSuccess == null
          ? localization.gtcNeverSynchronized
          : localization.gtcLastSuccessful(_formatDate(context, lastSuccess)),
    );

    final nextRetry = syncState?.nextRetryDate;
    if (nextRetry != null) {
      messages.add(localization.gtcNextRetry(_formatDate(context, nextRetry)));
    }

    final error = gtcState.syncError ?? syncState?.lastError;
    if (error != null && error.isNotEmpty) {
      // The import cubit reports a few fixed messages. They are translated
      // here, where a locale is available, because the cubit has none, so a
      // Swedish user does not read English sentences in their settings.
      messages.add(localization.gtcSyncFailed(_localizeError(context, error)));
      messages.add(localization.gtcPreviousEntriesRetained);
    }

    return ListTile(
      leading: const PhosphorIcon(PhosphorIconsLight.info),
      title: Text(localization.gtcSettings),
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
    'Choose a GTC class first.' => localization.gtcChooseClassFirst,
    'The selected class is no longer offered by the school.' =>
      localization.gtcClassNoLongerOffered,
    _ => message,
  };
}
/// The seven weekday times, with one row that sets them all at once.
final class _AlarmTimesPicker extends StatefulWidget {
  const _AlarmTimesPicker({
    required this.initialTimes,
    required this.locale,
    required this.everyDayLabel,
  });

  /// The seven times the sheet opened with, so cancelling changes nothing.
  final List<int> initialTimes;
  final String locale;
  final String Function(int minute) everyDayLabel;

  /// The short name of weekday [weekday], where 1 is Monday.
  ///
  /// Read from `intl`, which already carries every locale the app supports, so
  /// a new language needs no extra strings.
  String weekdayName(int weekday) {
    final monday = DateTime(2026, 1, 5);
    return DateFormat.E(locale).format(monday.add(Duration(days: weekday - 1)));
  }

  @override
  State<_AlarmTimesPicker> createState() => _AlarmTimesPickerState();
}

final class _AlarmTimesPickerState extends State<_AlarmTimesPicker> {
  late List<int> _times;

  @override
  void initState() {
    super.initState();
    _times = List<int>.of(widget.initialTimes);
  }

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
              AppLocalizations.of(context).gtcAlarmTime,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: plannerColorsOf(context).text,
              ),
            ),
            const SizedBox(height: plannerSpaceL),
            ListTile(
              leading: const PhosphorIcon(PhosphorIconsLight.clockCountdown),
              title: Text(widget.everyDayLabel(_times.first)),
              subtitle: Text(
                AppLocalizations.of(context).gtcAlarmTimeOneTime,
              ),
              trailing: const PhosphorIcon(PhosphorIconsLight.caretRight),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                    hour: _times.first ~/ 60,
                    minute: _times.first % 60,
                  ),
                );
                if (picked == null) return;
                setState(() {
                  _times = List<int>.filled(
                    7,
                    picked.hour * 60 + picked.minute,
                  );
                });
              },
            ),
            const Divider(height: 24),
            for (var day = 0; day < 7; day++)
              ListTile(
                leading: const PhosphorIcon(PhosphorIconsLight.calendar),
                title: Text(widget.weekdayName(day + 1)),
                trailing: TextButton(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: _times[day] ~/ 60,
                        minute: _times[day] % 60,
                      ),
                    );
                    if (picked == null) return;
                    setState(() {
                      _times[day] = picked.hour * 60 + picked.minute;
                    });
                  },
                  child: Text(_minuteOfDayLabel(context, _times[day])),
                ),
              ),
            const SizedBox(height: plannerSpaceL),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(List<int>.of(_times)),
              child: Text(AppLocalizations.of(context).save),
            ),
          ],
        ),
      ),
    );
  }
}