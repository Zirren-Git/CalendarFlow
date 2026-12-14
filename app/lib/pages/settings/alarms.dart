import 'package:flow/cubits/settings.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:settings_leap/settings_leap.dart';

import 'home.dart';

/// Reminder behaviour that applies to imported lessons and tests.
///
/// The per-source offsets live on the GTC & GTG page, because they decide which
/// reminders an import creates. This page decides what happens to a reminder
/// after that: whether it may ring in quiet hours, and how far snooze moves it.
final alarmSettingsPage = SettingsLeapPage<FlowSettings>(
  displayName: (context) => AppLocalizations.of(context).alarmSettings,
  icon: PhosphorIconsLight.alarm,
  appBarBuilder: flowSettingsAppBar,
  sections: {
    'quiet': SettingsLeapSection(
      displayName: (context) => AppLocalizations.of(context).quietHours,
      descriptionBuilder: (context) =>
          AppLocalizations.of(context).quietHoursDescription,
      settings: [
        SettingsLeapBoolSetting(
          id: 'quietHours',
          displayName: (context) => AppLocalizations.of(context).quietHours,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).quietHoursDescription,
          icon: PhosphorIconsLight.moon,
          read: (state) => state.alarmQuietHoursEnabled,
          write: (context, value) => context
              .read<SettingsCubit>()
              .changeAlarmQuietHours(enabled: value),
        ),
        SettingsLeapCustomSetting(
          id: 'quietStart',
          displayName: (context) => AppLocalizations.of(context).quietStart,
          icon: PhosphorIconsLight.clock,
          builder: (context, state) => ListTile(
            leading: const PhosphorIcon(PhosphorIconsLight.clock),
            title: Text(AppLocalizations.of(context).quietStart),
            subtitle: Text(_formatMinute(state.alarmQuietStart)),
            onTap: () => _pickMinute(
              context,
              title: AppLocalizations.of(context).quietStart,
              minute: state.alarmQuietStart,
              onPicked: (minute) =>
                  context.read<SettingsCubit>().changeAlarmQuietHours(
                    enabled: state.alarmQuietHoursEnabled,
                    start: minute,
                  ),
            ),
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'quietEnd',
          displayName: (context) => AppLocalizations.of(context).quietEnd,
          icon: PhosphorIconsLight.clockCountdown,
          builder: (context, state) => ListTile(
            leading: const PhosphorIcon(PhosphorIconsLight.clockCountdown),
            title: Text(AppLocalizations.of(context).quietEnd),
            subtitle: Text(_formatMinute(state.alarmQuietEnd)),
            onTap: () => _pickMinute(
              context,
              title: AppLocalizations.of(context).quietEnd,
              minute: state.alarmQuietEnd,
              onPicked: (minute) =>
                  context.read<SettingsCubit>().changeAlarmQuietHours(
                    enabled: state.alarmQuietHoursEnabled,
                    end: minute,
                  ),
            ),
          ),
        ),
        SettingsLeapCustomSetting(
          id: 'snooze',
          displayName: (context) => AppLocalizations.of(context).snoozeMinutes,
          icon: PhosphorIconsLight.clock,
          builder: (context, state) => ListTile(
            leading: const PhosphorIcon(PhosphorIconsLight.clock),
            title: Text(AppLocalizations.of(context).snoozeMinutes),
            subtitle: Text(
              '${state.alarmSnoozeMinutes}'
              ' ${AppLocalizations.of(context).gtcIntervalMinutes(state.alarmSnoozeMinutes)}',
            ),
            onTap: () async {
              final selected = await showDialog<int>(
                context: context,
                builder: (context) =>
                    _SnoozePicker(initialMinutes: state.alarmSnoozeMinutes),
              );
              if (selected != null && context.mounted) {
                await context.read<SettingsCubit>().changeAlarmSnoozeMinutes(
                  selected,
                );
              }
            },
          ),
        ),
      ],
    ),
  },
);

Future<void> _pickMinute(
  BuildContext context, {
  required String title,
  required int minute,
  required ValueChanged<int> onPicked,
}) async {
  final initial = TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  final picked = await showTimePicker(
    context: context,
    initialTime: initial,
    helpText: title,
  );
  if (picked == null) return;
  onPicked(picked.hour * 60 + picked.minute);
}

class _SnoozePicker extends StatelessWidget {
  const _SnoozePicker({required this.initialMinutes});

  final int initialMinutes;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final controller = TextEditingController(text: '$initialMinutes');
    return ResponsiveAlertDialog(
      title: Text(localizations.snoozeMinutes),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        autofocus: true,
        decoration: InputDecoration(
          labelText: localizations.snoozeMinutes,
          helperText: localizations.snoozeMinutesDescription,
        ),
        inputFormatters: [
          // Digits only, so a negative or fractional snooze is not possible.
          FilteringTextInputFormatter.digitsOnly,
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localizations.cancel),
        ),
        ElevatedButton(
          onPressed: () =>
              Navigator.of(context)
                  .pop(int.tryParse(controller.text) ?? initialMinutes),
          child: Text(localizations.save),
        ),
      ],
    );
  }
}

String _formatMinute(int minute) {
  final hour = minute ~/ 60;
  final value = minute % 60;
  return '${hour.toString().padLeft(2, '0')}:${value.toString().padLeft(2, '0')}';
}
