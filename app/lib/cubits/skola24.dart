import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flow/api/storage/skola24/background.dart';
import 'package:flow/api/storage/skola24/selection.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/alarm.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow_skola24/flow_skola24.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// State shown by the Skola24 settings page.
final class Skola24State {
  final bool enabled;
  final String classCode;
  final String personId;
  final int intervalMinutes;
  final int weeksAhead;
  final int weeksBehind;
  final List<Skola24Class> classes;
  final bool loadingClasses;
  final String? classListError;
  final Skola24SyncState? syncState;
  final bool syncing;
  final String? syncError;

  /// Lessons of the timetable, grouped per day, for the schedule tab.
  final List<Skola24ScheduleDay> scheduleDays;

  /// Whether the schedule tab is loading its timetable.
  final bool scheduleLoading;

  /// Why the schedule tab could not load its timetable.
  final String? scheduleError;

  /// When the currently shown timetable was fetched.
  final DateTime? scheduleLoadedAt;

  const Skola24State({
    required this.enabled,
    required this.classCode,
    required this.personId,
    required this.intervalMinutes,
    required this.weeksAhead,
    required this.weeksBehind,
    this.classes = const [],
    this.loadingClasses = false,
    this.classListError,
    this.syncState,
    this.syncing = false,
    this.syncError,
    this.scheduleDays = const [],
    this.scheduleLoading = false,
    this.scheduleError,
    this.scheduleLoadedAt,
  });

  Skola24State copyWith({
    bool? enabled,
    String? classCode,
    String? personId,
    int? intervalMinutes,
    int? weeksAhead,
    int? weeksBehind,
    List<Skola24Class>? classes,
    bool? loadingClasses,
    Object? classListError = _unset,
    Object? syncState = _unset,
    bool? syncing,
    Object? syncError = _unset,
    List<Skola24ScheduleDay>? scheduleDays,
    bool? scheduleLoading,
    Object? scheduleError = _unset,
    Object? scheduleLoadedAt = _unset,
  }) {
    return Skola24State(
      enabled: enabled ?? this.enabled,
      classCode: classCode ?? this.classCode,
      personId: personId ?? this.personId,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      weeksAhead: weeksAhead ?? this.weeksAhead,
      weeksBehind: weeksBehind ?? this.weeksBehind,
      classes: classes ?? this.classes,
      loadingClasses: loadingClasses ?? this.loadingClasses,
      classListError: identical(classListError, _unset)
          ? this.classListError
          : classListError as String?,
      syncState: identical(syncState, _unset)
          ? this.syncState
          : syncState as Skola24SyncState?,
      syncing: syncing ?? this.syncing,
      syncError: identical(syncError, _unset)
          ? this.syncError
          : syncError as String?,
      scheduleDays: scheduleDays ?? this.scheduleDays,
      scheduleLoading: scheduleLoading ?? this.scheduleLoading,
      scheduleError: identical(scheduleError, _unset)
          ? this.scheduleError
          : scheduleError as String?,
      scheduleLoadedAt: identical(scheduleLoadedAt, _unset)
          ? this.scheduleLoadedAt
          : scheduleLoadedAt as DateTime?,
    );
  }

  static const Object _unset = Object();
}

/// The days the schedule tab shows, in order.
///
/// The upstream schedule is a flat list of lessons, each carrying its own date,
/// so grouping is the only preparation the display needs.
List<Skola24ScheduleDay> groupSkola24ScheduleByDay(
  List<Skola24ScheduleLesson> lessons,
) {
  final byDay = <DateTime, List<Skola24ScheduleLesson>>{};
  for (final lesson in lessons) {
    final day = DateTime(
      lesson.start.year,
      lesson.start.month,
      lesson.start.day,
    );
    byDay.putIfAbsent(day, () => <Skola24ScheduleLesson>[]).add(lesson);
  }
  final days =
      byDay.entries
          .map(
            (entry) => Skola24ScheduleDay(
              date: entry.key,
              lessons: entry.value
                ..sort((left, right) => left.start.compareTo(right.start)),
            ),
          )
          .toList()
        ..sort((left, right) => left.date.compareTo(right.date));
  return List<Skola24ScheduleDay>.unmodifiable(days);
}

/// One lesson that reminders are attached to, however it was obtained.
final class _AlarmSubject {
  const _AlarmSubject({
    required this.eventId,
    required this.name,
    required this.start,
    required this.lessonGuid,
  });

  /// Identifier the alarms are keyed by. Imported items use the id of the
  /// calendar item; a lesson that is only shown on the schedule tab uses the
  /// upstream identity, which is stable while the lesson keeps its date.
  final String eventId;
  final String name;
  final DateTime start;

  /// Upstream identity of the lesson, used to filter the subjects down to the
  /// ones the user asked to be reminded about. An imported item carries it from
  /// its provenance snapshot, which is where the importer recorded it.
  final String lessonGuid;
}

/// One day of the Skola24 timetable, as the schedule tab shows it.
final class Skola24ScheduleDay {
  const Skola24ScheduleDay({required this.date, required this.lessons});

  final DateTime date;
  final List<Skola24ScheduleLesson> lessons;
}

/// The scope of the current selection.
///
/// A personal ID wins over a class because a personal ID is more specific.
extension Skola24StateScope on Skola24State {
  String get currentScope => personId.isNotEmpty ? personId : classCode;
}

/// Coordinates Skola24 settings, foreground scheduling, and manual updates.
final class Skola24Cubit extends Cubit<Skola24State> {
  final SettingsCubit settingsCubit;
  final Skola24Service service;

  /// Optional alarm sink; imported events receive alarms from the configured
  /// offsets.
  final AlarmCubit? alarmCubit;

  StreamSubscription<FlowSettings>? _settingsSubscription;
  Timer? _timer;
  FlowSettings? _lastSettings;
  bool _loadingSchedule = false;
  bool _initialized = false;

  Skola24Cubit(this.settingsCubit, this.service, {this.alarmCubit})
    : super(
        Skola24State(
          enabled: settingsCubit.state.skola24Enabled,
          classCode: settingsCubit.state.skola24ClassCode,
          personId: settingsCubit.state.skola24PersonId,
          intervalMinutes: settingsCubit.state.skola24IntervalMinutes,
          weeksAhead: settingsCubit.state.skola24WeeksAhead,
          weeksBehind: settingsCubit.state.skola24WeeksBehind,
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
            a.groupName.toLowerCase().compareTo(b.groupName.toLowerCase()),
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

  /// Enables or disables the Skola24 import.
  ///
  /// Disabling never removes imported entries. Enabling requires a selected
  /// class or a personal ID and starts an immediate update.
  Future<bool> setEnabled(bool enabled) async {
    if (enabled && !hasSelection) return false;
    await settingsCubit.changeSkola24Enabled(enabled);
    return true;
  }

  /// Whether a class or a personal ID is selected.
  bool get hasSelection =>
      state.classCode.isNotEmpty || state.personId.isNotEmpty;

  /// The scope of the current selection.
  ///
  /// The scope keys the imported calendar items. A person selection wins over
  /// a class selection because a personal ID is more specific.
  String get currentScope => state.currentScope;

  /// Selects the desired class.
  Future<void> setClass(String classCode) async {
    final normalized = classCode.trim();
    if (!isValidSkola24ClassCode(normalized)) {
      throw ArgumentError.value(
        classCode,
        'classCode',
        'Invalid Skola24 class code.',
      );
    }
    if (normalized == state.classCode) return;
    await settingsCubit.changeSkola24ClassCode(normalized);
  }

  /// Selects the person whose schedule is imported.
  Future<void> setPersonId(String personId) async {
    final normalized = personId.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(personId, 'personId', 'Must not be empty.');
    }
    if (normalized == state.personId) return;
    await settingsCubit.changeSkola24PersonId(normalized);
  }

  /// Clears the personal ID, so the class schedule is used again.
  Future<void> clearPersonId() async {
    if (state.personId.isEmpty) return;
    await settingsCubit.clearSkola24PersonId();
  }

  /// Changes the update interval in canonical minutes.
  Future<void> setInterval(int minutes) async {
    await settingsCubit.changeSkola24IntervalMinutes(minutes);
  }

  /// Changes how many weeks ahead of the current week are imported.
  Future<void> setWeeksAhead(int weeks) async {
    await settingsCubit.changeSkola24WeeksAhead(weeks);
  }

  /// Changes how many weeks behind the current week are imported.
  Future<void> setWeeksBehind(int weeks) async {
    await settingsCubit.changeSkola24WeeksBehind(weeks);
  }

  /// Loads the timetable for the schedule tab.
  ///
  /// The timetable is fetched from the API rather than read from the local
  /// calendar, so the schedule tab works whether or not the lessons are also
  /// installed as ordinary calendar items.
  Future<void> loadSchedule({bool force = false}) async {
    if (_loadingSchedule) return;
    final scope = currentScope;
    if (scope.isEmpty) {
      emit(
        state.copyWith(
          scheduleError: 'Choose a class or enter an ID first.',
          scheduleLoading: false,
        ),
      );
      return;
    }

    _loadingSchedule = true;
    emit(state.copyWith(scheduleLoading: true, scheduleError: null));
    try {
      final settings = settingsCubit.state;
      final cached = service.lastSchedule;
      final lessons = cached.isEmpty || force
          ? await service.fetchSchedule(
              selection: (await _buildSelection(scope))!,
              weeksAhead: settings.skola24WeeksAhead,
              weeksBehind: settings.skola24WeeksBehind,
            )
          : cached;
      if (isClosed) return;
      emit(
        state.copyWith(
          scheduleDays: groupSkola24ScheduleByDay(lessons),
          scheduleLoading: false,
          scheduleLoadedAt: DateTime.now(),
        ),
      );
      // The reminders follow the same timetable, so they stay correct after a
      // manual refresh of the tab.
      await applyImportedAlarms();
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          scheduleLoading: false,
          scheduleError: _errorMessage(error),
        ),
      );
    } finally {
      _loadingSchedule = false;
    }
  }

  /// Applies the configured alarm offsets to every imported event.
  Future<void> applyImportedAlarms() async {
    final alarms = alarmCubit;
    if (alarms == null) return;
    final offsets =
        _lastSettings?.skola24AlarmOffsets ??
        settingsCubit.state.skola24AlarmOffsets;
    final quiet = _lastSettings ?? settingsCubit.state;
    // Reminders follow the timetable, not the local calendar: when the lessons
    // are only shown on the schedule tab they are never installed as calendar
    // items, so the alarms are built from the fetched schedule instead.
    final items = settingsCubit.state.skola24ImportToCalendar
        ? await service.managedItems()
        : const <Skola24ManagedItem>[];
    final scheduled = settingsCubit.state.skola24ImportToCalendar
        ? const <Skola24ScheduleLesson>[]
        : service.lastSchedule;
    // A lesson the user hid on the schedule tab is one they do not follow, so
    // its reminder goes with it rather than nagging about something they
    // deliberately took off their timetable.
    final hiddenLessons = settingsCubit.state.skola24HiddenLessons.toSet();
    // The lessons the user chose to be reminded about. An empty choice keeps
    // every lesson, so the set is only a filter once it holds something.
    final notified = settingsCubit.state.skola24NotifiedLessons.toSet();
    bool isNotified(String lessonGuid) =>
        notified.isEmpty || notified.contains(lessonGuid);
    final subjects = <_AlarmSubject>[
      for (final item in items)
        _AlarmSubject(
          eventId: item.alarmEventId,
          name: item.name,
          start: item.start,
          lessonGuid: item.lessonGuid,
        ),
      for (final lesson in scheduled)
        if (!hiddenLessons.contains(lesson.lessonGuid))
          _AlarmSubject(
            eventId: 'skola24:${lesson.upstreamId}',
            name: lesson.name,
            start: lesson.start,
            lessonGuid: lesson.lessonGuid,
          ),
    ];
    final keeping = subjects
        .where((subject) => isNotified(subject.lessonGuid))
        .toList(growable: false);
    final now = DateTime.now();
    final knownIds = <String>{};
    for (final subject in keeping) {
      final eventId = subject.eventId;
      knownIds.add(eventId);
      if (subject.start.isBefore(now) || offsets.isEmpty) {
        await alarms.removeAlarmsForEvent(eventId);
        continue;
      }
      final existing = alarms.alarmsForEvent(eventId);
      final existingOffsets = existing
          .map((alarm) => alarm.offsetMinutes)
          .toSet();
      final desiredOffsets = offsets.toSet();
      if (existing.length == offsets.length &&
          existingOffsets.length == desiredOffsets.length &&
          existingOffsets.containsAll(desiredOffsets)) {
        continue;
      }
      await alarms.setAlarmsForEvent(
        eventId,
        [
        for (final offset in offsets)
          Alarm(
            date: applyQuietHours(
              subject.start.subtract(Duration(minutes: offset)),
              enabled: quiet.alarmQuietHoursEnabled,
              startMinute: quiet.alarmQuietStart,
              endMinute: quiet.alarmQuietEnd,
            ),
            title: subject.name,
            eventId: eventId,
            offsetMinutes: offset,
            snoozeMinutes: quiet.alarmSnoozeMinutes,
          ),
        ],
        // Quiet hours move a reminder later, which can put it after the
        // lesson it announces. The alarm cubit drops those, but only when
        // it is told the lesson start, so say so here.
        eventStart: subject.start,
      );
    }
    // Prune alarms of entries that disappeared from the schedule. Only ids
    // that this feature previously wrote are considered, so alarms the user
    // created on ordinary events are never touched.
    final tracked = settingsCubit.state.skola24AlarmEventIds.toSet();
    for (final eventId in tracked.difference(knownIds)) {
      await alarms.removeAlarmsForEvent(eventId);
    }
    if (tracked.length != knownIds.length || !tracked.containsAll(knownIds)) {
      await settingsCubit.changeSkola24AlarmEventIds(knownIds.toList());
    }
  }

  /// Runs an update immediately, bypassing the normal interval.
  Future<void> syncNow() async {
    final scope = currentScope;
    if (scope.isEmpty) {
      emit(state.copyWith(syncError: 'Choose a class or enter an ID first.'));
      return;
    }
    if (state.syncing) return;

    final selection = await _buildSelection(scope);
    if (selection == null) return;

    emit(state.copyWith(syncing: true, syncError: null));
    try {
      final syncState = await service.synchronize(
        selection: selection,
        weeksAhead: state.weeksAhead,
        weeksBehind: state.weeksBehind,
        // Lessons are only written into the main calendar when the import is
        // on; otherwise they stay on the schedule tab.
        persist: settingsCubit.state.skola24ImportToCalendar,
        // A lesson the user hid is excluded from the timetable, the calendar
        // and its reminders alike.
        excludedLessonGuids: settingsCubit.state.skola24HiddenLessons.toSet(),
      );
      if (isClosed) return;
      emit(
        state.copyWith(syncing: false, syncState: syncState, syncError: null),
      );
      await applyImportedAlarms();
    } catch (error) {
      Skola24SyncState? persistedState;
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

    // The selection can change while an older request is in flight. Apply the
    // newly selected schedule as soon as that request releases the service.
    final current = currentScope;
    if (!isClosed && state.enabled && current.isNotEmpty && current != scope) {
      await syncNow();
    }
  }

  /// Builds the selection for [scope].
  ///
  /// Returns `null` when the class cannot be resolved, because the class list
  /// is the only place that holds the upstream guid of a class.
  Future<Skola24Selection?> _buildSelection(String scope) async {
    if (state.personId.isNotEmpty) {
      return Skola24Selection.person(scope: scope);
    }

    final classes = state.classes.isEmpty
        ? await service.fetchClasses()
        : state.classes;
    for (final item in classes) {
      if (item.groupName == scope || item.groupGuid == scope) {
        return Skola24Selection.class_(
          classGuid: item.groupGuid,
          className: item.groupName,
        );
      }
    }

    // The class list was not loaded yet. Fetch it once and try again.
    final fetched = await service.fetchClasses();
    for (final item in fetched) {
      if (item.groupName == scope || item.groupGuid == scope) {
        return Skola24Selection.class_(
          classGuid: item.groupGuid,
          className: item.groupName,
        );
      }
    }

    if (isClosed) return null;
    emit(
      state.copyWith(
        syncError: 'The selected class is no longer offered by the school.',
      ),
    );
    return null;
  }

  /// Checks whether an automatic update is due.
  Future<void> checkDue() async {
    if (!state.enabled || currentScope.isEmpty || state.syncing) return;

    try {
      final due = await service.isDue(
        scope: currentScope,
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
        enabled: settings.skola24Enabled,
        classCode: settings.skola24ClassCode,
        personId: settings.skola24PersonId,
        intervalMinutes: settings.skola24IntervalMinutes,
        weeksAhead: settings.skola24WeeksAhead,
        weeksBehind: settings.skola24WeeksBehind,
      ),
    );

    final classChanged =
        previous?.skola24ClassCode != settings.skola24ClassCode;
    final personChanged = previous?.skola24PersonId != settings.skola24PersonId;
    final enabledChanged = previous?.skola24Enabled != settings.skola24Enabled;
    final intervalChanged =
        previous?.skola24IntervalMinutes != settings.skola24IntervalMinutes;
    final weeksAheadChanged =
        previous?.skola24WeeksAhead != settings.skola24WeeksAhead;
    final weeksBehindChanged =
        previous?.skola24WeeksBehind != settings.skola24WeeksBehind;
    final alarmOffsetsChanged = !const ListEquality<int>().equals(
      previous?.skola24AlarmOffsets ?? const [],
      settings.skola24AlarmOffsets,
    );
    // Turning the calendar import on or off decides what is written to the
    // local calendar, and hiding a lesson takes it back out of an import that
    // already wrote it. Both were missing here, so the change only took effect
    // at the next scheduled sync.
    final importToCalendarChanged =
        previous?.skola24ImportToCalendar != settings.skola24ImportToCalendar;
    final hiddenLessonsChanged = !const ListEquality<String>().equals(
      previous?.skola24HiddenLessons ?? const [],
      settings.skola24HiddenLessons,
    );
    final notifiedLessonsChanged = !const ListEquality<String>().equals(
      previous?.skola24NotifiedLessons ?? const [],
      settings.skola24NotifiedLessons,
    );

    if (alarmOffsetsChanged ||
        weeksAheadChanged ||
        weeksBehindChanged ||
        importToCalendarChanged ||
        hiddenLessonsChanged ||
        notifiedLessonsChanged) {
      // The user changed what is imported or reminded, so rebuild the alarms
      // of the events already in the calendar.
      await applyImportedAlarms();
    }
    if (intervalChanged) {
      // The next automatic check uses the new interval.
      await checkDue();
    }
    if (intervalChanged || enabledChanged) {
      await _configureBackground();
    }
    if (settings.skola24Enabled &&
        (classChanged ||
            personChanged ||
            enabledChanged ||
            importToCalendarChanged ||
            hiddenLessonsChanged)) {
      await syncNow();
      // A change that arrived while the synchronization above was still running
      // was dropped by its own in-flight guard, so the calendar would keep what
      // the user just asked to remove. Run it again now the service is free.
      final settled = settingsCubit.state;
      final queued = settled.skola24ImportToCalendar !=
              settings.skola24ImportToCalendar ||
          !const ListEquality<String>().equals(
            settled.skola24HiddenLessons,
            settings.skola24HiddenLessons,
          );
      if (queued) await syncNow();
    }
  }

  Future<void> _configureBackground() async {
    try {
      await configureSkola24BackgroundSync(
        enabled: state.enabled && state.currentScope.isNotEmpty,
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
  if (error case final Skola24Exception exception) return exception.message;
  return error.toString();
}
