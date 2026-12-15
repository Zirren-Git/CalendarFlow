import 'dart:async';

import 'package:collection/collection.dart';
import 'package:dart_mappable/dart_mappable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'settings.dart';

part 'alarm.mapper.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

@MappableClass()
final class Alarm with AlarmMappable {
  final String id;
  final int notificationId;
  final DateTime date;
  final String title;
  final String description;
  final bool isActive;

  /// Base64 identifier of the calendar item this alarm belongs to, or `null`
  /// for a standalone alarm that is not attached to any event.
  final String? eventId;

  /// Minutes before the event start, when the alarm was created from an
  /// offset. Kept for display only; [date] is the source of truth.
  final int? offsetMinutes;

  /// Snooze length used to postpone this alarm, in minutes.
  ///
  /// It is stored so the alarm page can say how it will postpone and so a
  /// restored alarm can be snoozed again without another settings read.
  final int snoozeMinutes;

  const Alarm({
    this.id = '',
    this.notificationId = 0,
    required this.date,
    this.title = '',
    this.description = '',
    this.isActive = true,
    this.eventId,
    this.offsetMinutes,
    this.snoozeMinutes = 10,
  });
}

@MappableClass()
final class AlarmState with AlarmStateMappable {
  static const String alarmsKey = 'alarms';

  final List<Alarm> alarms;

  const AlarmState({this.alarms = const []});

  factory AlarmState.fromPrefs(SharedPreferences prefs) => AlarmState(
    alarms:
        prefs.getStringList(alarmsKey)?.map(AlarmMapper.fromJson).toList() ??
        [],
  );

  Future<void> save(SharedPreferences prefs) =>
      prefs.setStringList(alarmsKey, alarms.map((e) => e.toJson()).toList());
}

class AlarmCubit extends Cubit<AlarmState> {
  final SharedPreferences _prefs;

  /// Whether the user still wants to be interrupted, read from the same
  /// preferences the settings cubit writes.
  ///
  /// Read here rather than shared as state because the alarm cubit outlives a
  /// settings change within a session, and an alarm scheduled from a background
  /// fetch must respect what the user chose moments ago.
  bool get _notificationsAllowed =>
      _prefs.getBool(FlowSettings.notificationsEnabledKey) ?? true;
  var _generatedIds = 0;

  AlarmCubit(this._prefs) : super(AlarmState.fromPrefs(_prefs)) {
    final normalized = _normalizeAlarms(state.alarms);
    if (!const ListEquality<Alarm>().equals(normalized, state.alarms)) {
      emit(state.copyWith(alarms: normalized));
      unawaited(_save());
    }
  }

  Alarm? getAlarm(String id) =>
      state.alarms.firstWhereOrNull((e) => e.id == id);

  /// Every alarm attached to [eventId], soonest first.
  List<Alarm> alarmsForEvent(String? eventId) {
    if (eventId == null || eventId.isEmpty) return const [];
    final alarms = state.alarms.where((e) => e.eventId == eventId).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return alarms;
  }

  /// Replaces the alarms of [eventId] with [alarms], keeping the alarms of
  /// other events untouched. Each alarm is scheduled again.
  Future<void> setAlarmsForEvent(
    String? eventId,
    List<Alarm> alarms, {
    DateTime? eventStart,
  }) async {
    if (eventId == null || eventId.isEmpty) return;
    final keep = state.alarms
        .where((e) => e.eventId != eventId)
        .toList(growable: false);
    final normalized = <Alarm>[];
    for (final alarm in alarms) {
      // Quiet hours push a reminder later, and a reminder pushed past the
      // thing it announces is worse than no reminder: it rings during or
      // after the lesson and teaches the user to ignore alarms entirely.
      // This parameter existed for that check and was never read, so an
      // imported lesson could keep such an alarm.
      if (eventStart != null && !alarm.date.isBefore(eventStart)) continue;
      final withEvent = alarm.copyWith(eventId: eventId);
      final prepared = _normalizeAlarm(withEvent);
      normalized.add(prepared);
    }
    final newState = state.copyWith(alarms: [...keep, ...normalized]);
    emit(newState);
    for (final alarm in normalized) {
      await _scheduleAlarm(alarm, allowed: _notificationsAllowed);
    }
    await _save();
  }

  /// Deletes every alarm attached to [eventId].
  Future<void> removeAlarmsForEvent(String? eventId) async {
    if (eventId == null || eventId.isEmpty) return;
    final removed = state.alarms
        .where((e) => e.eventId == eventId)
        .toList(growable: false);
    if (removed.isEmpty) return;
    emit(
      state.copyWith(
        alarms: state.alarms.where((e) => e.eventId != eventId).toList(),
      ),
    );
    for (final alarm in removed) {
      await _cancelAlarm(alarm);
    }
    await _save();
  }

  Future<bool> addAlarm(Alarm alarm) async {
    final normalized = _normalizeAlarm(alarm);
    final newState = state.copyWith(alarms: [...state.alarms, normalized]);
    emit(newState);
    final scheduled = await _scheduleAlarm(
      normalized,
      allowed: _notificationsAllowed,
    );
    if (!scheduled) {
      emit(
        state.copyWith(
          alarms: state.alarms
              .map(
                (alarm) => alarm.id == normalized.id
                    ? alarm.copyWith(isActive: false)
                    : alarm,
              )
              .toList(),
        ),
      );
    }
    await _save();
    return scheduled;
  }

  Future<void> removeAlarm(String id) async {
    final alarm = getAlarm(id);
    if (alarm == null) return;
    final newState = state.copyWith(
      alarms: state.alarms.where((e) => e.id != id).toList(),
    );
    emit(newState);
    await _cancelAlarm(alarm);
    return _save();
  }

  Future<bool> changeAlarm(String id, Alarm alarm) async {
    final existing = getAlarm(id);
    if (existing == null) return false;
    final normalized = _normalizeAlarm(
      alarm.copyWith(id: existing.id, notificationId: existing.notificationId),
    );
    final newState = state.copyWith(
      alarms: state.alarms.map((e) => e.id == id ? normalized : e).toList(),
    );
    emit(newState);
    final scheduled = await _scheduleAlarm(
      normalized,
      allowed: _notificationsAllowed,
    );
    if (!scheduled) {
      emit(
        state.copyWith(
          alarms: state.alarms
              .map(
                (alarm) => alarm.id == normalized.id
                    ? alarm.copyWith(isActive: false)
                    : alarm,
              )
              .toList(),
        ),
      );
    }
    await _save();
    return scheduled;
  }

  Future<void> rescheduleAlarms() async {
    final failedAlarmIds = <String>{};
    for (final alarm in state.alarms) {
      if (!await _scheduleAlarm(
        alarm,
        allowed: _notificationsAllowed,
      ) && alarm.isActive) {
        failedAlarmIds.add(alarm.id);
      }
    }
    if (failedAlarmIds.isNotEmpty) {
      emit(
        state.copyWith(
          alarms: state.alarms
              .map(
                (alarm) => failedAlarmIds.contains(alarm.id)
                    ? alarm.copyWith(isActive: false)
                    : alarm,
              )
              .toList(),
        ),
      );
      await _save();
    }
  }

  /// Postpones [id] by [minutes].
  ///
  /// Snoozing keeps the same alarm, so its notification id and its link to a
  /// calendar event stay intact.
  Future<bool> snoozeAlarm(String id, {required int minutes}) async {
    final existing = getAlarm(id);
    if (existing == null) return false;
    final snoozed = DateTime.now().add(Duration(minutes: minutes));
    return changeAlarm(
      id,
      existing.copyWith(date: snoozed, isActive: true, snoozeMinutes: minutes),
    );
  }

  /// Replaces every alarm with [alarms], keeping their ids and rescheduling.
  Future<void> restoreAlarms(List<Alarm> alarms) async {
    final normalized = _normalizeAlarms(alarms);
    emit(state.copyWith(alarms: normalized));
    await rescheduleAlarms();
    await _save();
  }

  Future<void> _save() => state.save(_prefs);

  List<Alarm> _normalizeAlarms(List<Alarm> alarms) {
    final notificationIds = <int>{};
    return alarms.map((alarm) {
      final normalized = _normalizeAlarm(
        alarm,
        usedNotificationIds: notificationIds,
      );
      notificationIds.add(normalized.notificationId);
      return normalized;
    }).toList();
  }

  Alarm _normalizeAlarm(
    Alarm alarm, {
    Set<int> usedNotificationIds = const {},
  }) {
    final id = alarm.id.isEmpty ? _createAlarmId() : alarm.id;
    final notificationId =
        alarm.notificationId <= 0 ||
            usedNotificationIds.contains(alarm.notificationId)
        ? _createNotificationId(usedNotificationIds)
        : alarm.notificationId;
    return alarm.copyWith(id: id, notificationId: notificationId);
  }

  String _createAlarmId() {
    _generatedIds += 1;
    return 'alarm-${DateTime.now().microsecondsSinceEpoch}-$_generatedIds';
  }

  int _createNotificationId(Set<int> usedNotificationIds) {
    var notificationId = DateTime.now().microsecondsSinceEpoch.remainder(
      0x7fffffff,
    );
    while (notificationId <= 0 ||
        usedNotificationIds.contains(notificationId)) {
      notificationId = (notificationId + 1).remainder(0x7fffffff);
    }
    return notificationId;
  }
}

/// [allowed] is the user's notifications setting. An alarm is still stored when
/// it is false — the user only said they do not want to be interrupted, not
/// that the reminder should be forgotten — so the alarm is cancelled rather than
/// dropped and a later change of mind finds it waiting.
Future<bool> _scheduleAlarm(Alarm alarm, {bool allowed = true}) async {
  if (!alarm.isActive || !allowed) {
    await _cancelAlarm(alarm);
    return true;
  }
  if (!alarm.date.isAfter(DateTime.now())) {
    await _cancelAlarm(alarm);
    return false;
  }
  try {
    if (!(await flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission() ??
        true)) {
      debugPrint('Notification permission not granted');
      return false;
    }
    if (!(await flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestExactAlarmsPermission() ??
        true)) {
      debugPrint('Exact alarms permission not granted');
      return false;
    }
    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: alarm.notificationId,
      title: alarm.title,
      body: alarm.description,
      scheduledDate: tz.TZDateTime.from(alarm.date, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'dev.flux.flow.alarm',
          'Alarm',
          channelDescription: 'Alarm reminders',
          audioAttributesUsage: AudioAttributesUsage.alarm,
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
    return true;
  } catch (e) {
    debugPrint('Error scheduling alarm: $e');
    return false;
  }
}

Future<void> _cancelAlarm(Alarm alarm) async {
  try {
    await flutterLocalNotificationsPlugin.cancel(id: alarm.notificationId);
  } catch (e) {
    debugPrint('Error canceling alarm: $e');
  }
}

/// Moves [date] to the end of quiet hours when it falls inside them.
///
/// Quiet hours are written as minutes since midnight and may cross midnight, so
/// an early-morning alarm is moved to the end of the same quiet window and an
/// evening alarm to the end of the next one. The calendar itself is never
/// changed; this only decides when the reminder rings.
DateTime applyQuietHours(
  DateTime date, {
  required bool enabled,
  required int startMinute,
  required int endMinute,
}) {
  if (!enabled) return date;
  final minuteOfDay = date.hour * 60 + date.minute;
  bool isQuiet;
  int dayOffset;
  if (startMinute <= endMinute) {
    isQuiet = minuteOfDay >= startMinute && minuteOfDay < endMinute;
    dayOffset = 0;
  } else {
    isQuiet = minuteOfDay >= startMinute || minuteOfDay < endMinute;
    dayOffset = minuteOfDay >= startMinute ? 1 : 0;
  }
  if (!isQuiet) return date;
  return DateTime(
    date.year,
    date.month,
    date.day + dayOffset,
    endMinute ~/ 60,
    endMinute % 60,
  );
}
