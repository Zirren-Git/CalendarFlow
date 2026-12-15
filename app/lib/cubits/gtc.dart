import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flow/api/storage/gtc/background.dart';
import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow_gtc/flow_gtc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// State shown by the GTC settings page.
final class GtcState {
  final bool enabled;
  final String selectedClassCode;
  final int intervalMinutes;
  final List<GtcClass> classes;
  final bool loadingClasses;
  final String? classListError;
  final GtcSyncState? syncState;
  final bool syncing;
  final String? syncError;

  /// Tests of the timetable, grouped per day, for the tests tab.
  final List<GtcTestDay> testDays;

  /// Whether the tests tab is loading its timetable.
  final bool testLoading;

  /// Why the tests tab could not load its timetable.
  final String? testError;

  /// When the currently shown timetable was fetched.
  final DateTime? testLoadedAt;

  const GtcState({
    required this.enabled,
    required this.selectedClassCode,
    required this.intervalMinutes,
    this.classes = const [],
    this.loadingClasses = false,
    this.classListError,
    this.syncState,
    this.syncing = false,
    this.syncError,
    this.testDays = const [],
    this.testLoading = false,
    this.testError,
    this.testLoadedAt,
  });

  GtcState copyWith({
    bool? enabled,
    String? selectedClassCode,
    int? intervalMinutes,
    List<GtcClass>? classes,
    bool? loadingClasses,
    Object? classListError = _unset,
    Object? syncState = _unset,
    bool? syncing,
    Object? syncError = _unset,
    List<GtcTestDay>? testDays,
    bool? testLoading,
    Object? testError = _unset,
    Object? testLoadedAt = _unset,
  }) {
    return GtcState(
      enabled: enabled ?? this.enabled,
      selectedClassCode: selectedClassCode ?? this.selectedClassCode,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      classes: classes ?? this.classes,
      loadingClasses: loadingClasses ?? this.loadingClasses,
      classListError: identical(classListError, _unset)
          ? this.classListError
          : classListError as String?,
      syncState: identical(syncState, _unset)
          ? this.syncState
          : syncState as GtcSyncState?,
      syncing: syncing ?? this.syncing,
      syncError: identical(syncError, _unset)
          ? this.syncError
          : syncError as String?,
      testDays: testDays ?? this.testDays,
      testLoading: testLoading ?? this.testLoading,
      testError: identical(testError, _unset)
          ? this.testError
          : testError as String?,
      testLoadedAt: identical(testLoadedAt, _unset)
          ? this.testLoadedAt
          : testLoadedAt as DateTime?,
    );
  }

  static const Object _unset = Object();
}

/// Coordinates GTC settings, foreground scheduling, and manual updates.
final class GtcCubit extends Cubit<GtcState> {
  final SettingsCubit settingsCubit;
  final GtcService service;

  /// Optional alarm sink; imported events receive alarms from the configured
  /// offsets. Tests and callers that do not care about alarms pass `null`.
  final AlarmCubit? alarmCubit;

  StreamSubscription<FlowSettings>? _settingsSubscription;
  Timer? _timer;
  FlowSettings? _lastSettings;
  bool _initialized = false;

  GtcCubit(this.settingsCubit, this.service, {this.alarmCubit})
    : super(
        GtcState(
          enabled: settingsCubit.state.gtcEnabled,
          selectedClassCode: settingsCubit.state.gtcClassCode,
          intervalMinutes: settingsCubit.state.gtcIntervalMinutes,
        ),
      ) {
    _lastSettings = settingsCubit.state;
    _settingsSubscription = settingsCubit.stream.listen(_settingsChanged);
  }

  /// Loads persisted status and starts foreground scheduling.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final syncState = await service.getState();
      if (!isClosed) emit(state.copyWith(syncState: syncState));
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(syncError: _errorMessage(error)));
      }
    }

    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(checkDue()),
    );

    await _configureBackground();
    await applyImportedAlarms();
    await checkDue();
  }

  /// Loads the class list shown in the class picker.
  Future<void> loadClasses({bool refresh = false}) async {
    if (isClosed || state.loadingClasses) return;
    if (!refresh && state.classes.isNotEmpty) return;

    emit(state.copyWith(loadingClasses: true, classListError: null));
    try {
      final classes = [...await service.fetchClasses()];
      if (isClosed) return;
      classes.sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
      emit(state.copyWith(classes: classes, loadingClasses: false));
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          loadingClasses: false,
          classListError: _errorMessage(error),
        ),
      );
    }
  }

  /// Enables or disables GTC synchronization.
  ///
  /// Disabling never removes imported entries. Enabling requires a selected
  /// class and starts an immediate update.
  Future<bool> setEnabled(bool enabled) async {
    if (enabled &&
        (state.selectedClassCode.isEmpty ||
            !isValidGtcClassCode(state.selectedClassCode.trim()))) {
      return false;
    }
    await settingsCubit.changeGtcEnabled(enabled);
    return true;
  }

  /// Selects the desired GTC class.
  Future<void> setClass(String classCode) async {
    final normalized = classCode.trim();
    if (!isValidGtcClassCode(normalized)) {
      throw ArgumentError.value(
        classCode,
        'classCode',
        'Invalid GTC class code.',
      );
    }
    if (normalized == state.selectedClassCode) return;
    await settingsCubit.changeGtcClassCode(normalized);
  }

  /// Changes the update interval in canonical minutes.
  Future<void> setInterval(int minutes) async {
    await settingsCubit.changeGtcIntervalMinutes(minutes);
  }

  /// Applies the configured alarm offsets to every imported event.
  ///
  /// Alarms are attached to the calendar item identifier, so an entry keeps
  /// its alarms across updates as long as it is not deleted upstream. Alarms
  /// of entries that no longer exist are removed, and alarms of events that
  /// have already happened are dropped so the alarm list stays relevant.
  Future<void> applyImportedAlarms() async {
    final alarms = alarmCubit;
    if (alarms == null) return;
    final offsets =
        _lastSettings?.gtcAlarmOffsets ?? settingsCubit.state.gtcAlarmOffsets;
    final settings = _lastSettings ?? settingsCubit.state;
    final quiet = settings;
    final items = await service.managedItems();
    final now = DateTime.now();
    final knownIds = <String>{};
    for (final item in items) {
      final eventId = item.alarmEventId;
      knownIds.add(eventId);
      if (item.start.isBefore(now) || offsets.isEmpty) {
        await alarms.removeAlarmsForEvent(eventId);
        continue;
      }
      final existing = alarms.alarmsForEvent(eventId);
      // The upstream schedule gives a test a calendar date and no time of day,
      // so the imported item starts at midnight on the day of the test.
      // Subtracting an offset from that lands the reminder in the evening
      // before, which is not a time anyone wants to be told about tomorrow's
      // exam. An entry that carries no time of its own is reminded at the
      // chosen time of day on the day itself instead; one with a real clock
      // time keeps its offset.
      final hasNoTimeOfDay =
          item.start.hour == 0 && item.start.minute == 0;
      final desired = <Alarm>[
        for (final offset in offsets)
          Alarm(
            date: applyQuietHours(
              hasNoTimeOfDay
                  ? _atWeekdayTime(item.start, settings.gtcAlarmTimes)
                  : item.start.subtract(Duration(minutes: offset)),
              enabled: quiet.alarmQuietHoursEnabled,
              startMinute: quiet.alarmQuietStart,
              endMinute: quiet.alarmQuietEnd,
            ),
            title: item.name,
            eventId: eventId,
            // A reminder placed at a time of day is not "before" anything, so
            // it carries no offset and the alarm page does not claim one.
            offsetMinutes: hasNoTimeOfDay ? null : offset,
            snoozeMinutes: quiet.alarmSnoozeMinutes,
          ),
      ];
      final desiredDates = desired.map((alarm) => alarm.date).toSet();
      final existingDates = existing.map((alarm) => alarm.date).toSet();
      // Compared as instants rather than offsets, because a test's reminder
      // no longer comes from a subtraction.
      if (existing.length == desired.length &&
          existingDates.length == desiredDates.length &&
          existingDates.containsAll(desiredDates)) {
        continue;
      }
      await alarms.setAlarmsForEvent(eventId, desired);
    }
    // Prune alarms of entries that disappeared from the schedule. Only ids
    // that this feature previously wrote are considered, so alarms the user
    // created on ordinary events are never touched.
    final tracked = settingsCubit.state.gtcAlarmEventIds.toSet();
    for (final eventId in tracked.difference(knownIds)) {
      await alarms.removeAlarmsForEvent(eventId);
    }
    if (tracked.length != knownIds.length || !tracked.containsAll(knownIds)) {
      await settingsCubit.changeGtcAlarmEventIds(knownIds.toList());
    }
  }

  /// Reads the tests for the tests tab, without writing anything to the
  /// calendar.
  ///
  /// One fetch serves the tab and nothing else, so it is separate from
  /// [syncNow], which also writes to the calendar and is gated by the interval.
  Future<void> loadTests({bool force = false}) async {
    final classCode = state.selectedClassCode.trim();
    if (classCode.isEmpty) return;
    // Re-entrancy guard, so a fast double tap does not stack two fetches.
    if (state.testLoading && !force) return;

    emit(state.copyWith(testLoading: true, testError: null));
    try {
      // Reuse the tests of the last successful fetch. The tab is re-entered
      // far more often than the schedule changes, and a re-fetch on every
      // visit hit the school site for nothing. Mirrors the Skola24 schedule.
      final cached = service.lastTests(classCode);
      final days = cached.isEmpty || force
          ? await service.fetchTests(classCode: classCode)
          : cached;
      if (isClosed) return;
      emit(
        state.copyWith(
          testLoading: false,
          testDays: days,
          testError: null,
          testLoadedAt: DateTime.now(),
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(testLoading: false, testError: _errorMessage(error)));
    }
  }

  /// Runs an update immediately, bypassing the normal interval.
  Future<void> syncNow() async {
    final classCode = state.selectedClassCode.trim();
    if (classCode.isEmpty) {
      emit(state.copyWith(syncError: 'Choose a GTC class first.'));
      return;
    }
    if (state.syncing) return;

    emit(state.copyWith(syncing: true, syncError: null));
    try {
      final syncState = await service.synchronize(
        classCode: classCode,
        // A test the user excluded is out of the calendar as well as its tab.
        excludedActivityIds: settingsCubit.state.gtcHiddenTests.toSet(),
        // With the tests on a tab of their own and no separate wish to also
        // have them in the calendar, nothing is written there.
        persist: settingsCubit.state.gtcImportToCalendar,
      );
      if (isClosed) return;
      emit(
        state.copyWith(syncing: false, syncState: syncState, syncError: null),
      );
      await applyImportedAlarms();
    } catch (error) {
      GtcSyncState? persistedState;
      try {
        persistedState = await service.getState();
      } catch (_) {
        // The synchronization error is still actionable even when the local
        // database cannot be read afterwards.
      }
      if (isClosed) return;
      final nextState = state.copyWith(
        syncing: false,
        syncError: _errorMessage(error),
      );
      emit(
        persistedState == null
            ? nextState
            : nextState.copyWith(syncState: persistedState),
      );
    }

    // A class can change while an older request is in flight. Apply the
    // newly selected class as soon as that request releases the service.
    final currentClass = state.selectedClassCode.trim();
    if (!isClosed &&
        state.enabled &&
        currentClass.isNotEmpty &&
        currentClass != classCode) {
      await syncNow();
    }
  }

  /// Checks whether an automatic update is due.
  Future<void> checkDue() async {
    if (!state.enabled || state.selectedClassCode.isEmpty || state.syncing) {
      return;
    }

    try {
      final due = await service.isDue(
        classCode: state.selectedClassCode,
        intervalMinutes: state.intervalMinutes,
      );
      if (due) await syncNow();
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(syncError: _errorMessage(error)));
    }
  }

  /// Called when the application returns to the foreground.
  void handleResume() {
    unawaited(checkDue());
  }

  Future<void> _settingsChanged(FlowSettings settings) async {
    final previous = _lastSettings;
    _lastSettings = settings;
    if (isClosed) return;

    emit(
      state.copyWith(
        enabled: settings.gtcEnabled,
        selectedClassCode: settings.gtcClassCode,
        intervalMinutes: settings.gtcIntervalMinutes,
      ),
    );

    final classChanged = previous?.gtcClassCode != settings.gtcClassCode;
    final enabledChanged = previous?.gtcEnabled != settings.gtcEnabled;
    final intervalChanged =
        previous?.gtcIntervalMinutes != settings.gtcIntervalMinutes;
    final alarmOffsetsChanged = !const ListEquality<int>().equals(
      previous?.gtcAlarmOffsets ?? const [],
      settings.gtcAlarmOffsets,
    );
    // The time of day decides when a reminder without one of its own is
    // delivered, so changing it has to rewrite the alarms of the tests already
    // in the calendar.
    final alarmTimeChanged = !const ListEquality<int>().equals(
      previous?.gtcAlarmTimes ?? const [],
      settings.gtcAlarmTimes,
    );
    // These decide what is written to the local calendar and what is left out
    // of it. They were missing here, so a change only took effect at the next
    // scheduled sync — which is up to a day later by default.
    final importToCalendarChanged =
        previous?.gtcImportToCalendar != settings.gtcImportToCalendar;
    final hiddenTestsChanged = !const ListEquality<String>().equals(
      previous?.gtcHiddenTests ?? const [],
      settings.gtcHiddenTests,
    );

    if (intervalChanged || enabledChanged) {
      await _configureBackground();
    }
    if (alarmOffsetsChanged ||
        importToCalendarChanged ||
        alarmTimeChanged) {
      // The user changed the alarm setting or what is imported, so rebuild
      // the alarms of the events already in the calendar.
      await applyImportedAlarms();
    }
    if (settings.gtcEnabled &&
        settings.gtcClassCode.isNotEmpty &&
        (classChanged ||
            enabledChanged ||
            importToCalendarChanged ||
            hiddenTestsChanged)) {
      await syncNow();
      // A change that arrived while the synchronization above was still running
      // was dropped by its own in-flight guard, so the calendar would keep what
      // the user just asked to remove. Run it again now the service is free.
      final settled = settingsCubit.state;
      final queued = settled.gtcImportToCalendar != settings.gtcImportToCalendar ||
          !const ListEquality<String>().equals(
            settled.gtcHiddenTests,
            settings.gtcHiddenTests,
          );
      if (queued) await syncNow();
    }
  }

  Future<void> _configureBackground() async {
    try {
      await configureGtcBackgroundSync(
        enabled: state.enabled && state.selectedClassCode.isNotEmpty,
        intervalMinutes: state.intervalMinutes,
      );
    } catch (_) {
      // Background registration is best effort. Foreground synchronization and
      // resume checks remain available when a platform rejects the schedule.
    }
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _settingsSubscription?.cancel();
    service.close();
    return super.close();
  }
}

String _errorMessage(Object error) {
  if (error case final GtcException exception) return exception.message;
  return error.toString();
}

/// The time a reminder on [day] is delivered at, read from [times].
///
/// [times] holds one minute-of-day per weekday, Monday first, so a school
/// morning can ring later than a weekend one. A day without an entry, or a
/// malformed one, falls back to the first entry rather than dropping the
/// reminder.
DateTime _atWeekdayTime(DateTime day, List<int> times) {
  final minutes = times[day.weekday - 1];
  return DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
}
