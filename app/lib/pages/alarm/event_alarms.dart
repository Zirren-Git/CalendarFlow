import 'dart:convert';
import 'dart:typed_data';

import 'package:flow/cubits/alarm.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Identifier used to link an alarm to a calendar item.
String eventAlarmId(Uint8List? itemId) {
  if (itemId == null) return '';
  return base64Encode(itemId);
}

/// Offsets offered when adding an alarm to an event, in minutes.
const eventAlarmOffsets = <int>[5, 10, 15, 30, 60, 120, 1440, 10080];

/// Editor for every alarm attached to one calendar item.
///
/// Alarms are scheduled relative to the event start, so an event can carry
/// several of them (for example one day before and ten minutes before).
class EventAlarmsView extends StatelessWidget {
  final String eventId;
  final DateTime? eventStart;
  final String eventName;

  const EventAlarmsView({
    super.key,
    required this.eventId,
    required this.eventStart,
    required this.eventName,
  });

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return BlocBuilder<AlarmCubit, AlarmState>(
      builder: (context, state) {
        final alarms = context.read<AlarmCubit>().alarmsForEvent(eventId);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (alarms.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  localization.noAlarmsForEvent,
                  textAlign: TextAlign.center,
                ),
              )
            else
              ...alarms.map(
                (alarm) => _AlarmRow(alarm: alarm, eventId: eventId),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const PhosphorIcon(PhosphorIconsLight.plus),
              label: Text(localization.addAlarm),
              onPressed: () =>
                  _addAlarm(context, eventId, eventStart, eventName),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addAlarm(
    BuildContext context,
    String eventId,
    DateTime? eventStart,
    String eventName,
  ) async {
    final cubit = context.read<AlarmCubit>();
    final existing = cubit.alarmsForEvent(eventId);
    final chosen = await showDialog<int>(
      context: context,
      builder: (context) => _OffsetPickerDialog(
        initialValue: existing.isNotEmpty ? existing.first.offsetMinutes : null,
      ),
    );
    if (chosen == null) return;
    final start = eventStart;
    if (start == null) return;
    final alarms = [
      ...existing,
      Alarm(
        date: start.subtract(Duration(minutes: chosen)),
        title: eventName,
        description: '',
        isActive: true,
        eventId: eventId,
        offsetMinutes: chosen,
      ),
    ];
    await cubit.setAlarmsForEvent(eventId, alarms, eventStart: start);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).alarmAdded)),
    );
  }
}

class _AlarmRow extends StatelessWidget {
  final Alarm alarm;
  final String eventId;

  const _AlarmRow({required this.alarm, required this.eventId});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    final cubit = context.read<AlarmCubit>();
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: PhosphorIcon(
          alarm.isActive
              ? PhosphorIconsLight.alarm
              : PhosphorIconsLight.bellSlash,
        ),
        title: Text(
          alarm.isActive
              ? localization.alarmActive
              : localization.alarmInactive,
        ),
        subtitle: Text(_formatOffset(context, alarm.offsetMinutes)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: alarm.isActive,
              onChanged: (value) {
                final alarms = cubit
                    .alarmsForEvent(eventId)
                    .map(
                      (e) => e.id == alarm.id ? e.copyWith(isActive: value) : e,
                    )
                    .toList();
                cubit.setAlarmsForEvent(eventId, alarms);
              },
            ),
            IconButton(
              icon: const PhosphorIcon(PhosphorIconsLight.trash),
              tooltip: localization.delete,
              onPressed: () {
                final alarms = cubit
                    .alarmsForEvent(eventId)
                    .where((e) => e.id != alarm.id)
                    .toList();
                cubit.setAlarmsForEvent(eventId, alarms);
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatOffset(BuildContext context, int? minutes) {
    final localization = AppLocalizations.of(context);
    if (minutes == null) return '';
    if (minutes % 1440 == 0) {
      final days = minutes ~/ 1440;
      return localization.alarmDaysBefore(days);
    }
    if (minutes % 60 == 0) {
      final hours = minutes ~/ 60;
      return localization.alarmHoursBefore(hours);
    }
    return localization.alarmMinutesBefore(minutes);
  }
}

class _OffsetPickerDialog extends StatelessWidget {
  final int? initialValue;

  const _OffsetPickerDialog({this.initialValue});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(localization.addAlarm),
      content: SizedBox(
        width: 320,
        child: ListView(
          shrinkWrap: true,
          children: [
            RadioGroup<int>(
              groupValue: initialValue,
              onChanged: (value) {
                if (value != null) Navigator.of(context).pop(value);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final minutes in eventAlarmOffsets)
                    ListTile(
                      leading: Radio<int>(value: minutes),
                      title: Text(_label(context, minutes)),
                      onTap: () => Navigator.of(context).pop(minutes),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localization.cancel),
        ),
      ],
    );
  }

  String _label(BuildContext context, int minutes) {
    final localization = AppLocalizations.of(context);
    if (minutes % 1440 == 0) {
      return localization.alarmDaysBefore(minutes ~/ 1440);
    }
    if (minutes % 60 == 0) {
      return localization.alarmHoursBefore(minutes ~/ 60);
    }
    return localization.alarmMinutesBefore(minutes);
  }
}
