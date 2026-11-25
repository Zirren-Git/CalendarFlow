import 'dart:async';

import 'package:flow/api/storage/gtc/background.dart';
import 'package:flow/api/storage/gtc/service.dart';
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
    );
  }

  static const Object _unset = Object();
}

/// Coordinates GTC settings, foreground scheduling, and manual updates.
final class GtcCubit extends Cubit<GtcState> {
  final SettingsCubit settingsCubit;
  final GtcService service;

  StreamSubscription<FlowSettings>? _settingsSubscription;
  Timer? _timer;
  FlowSettings? _lastSettings;
  bool _initialized = false;

  GtcCubit(this.settingsCubit, this.service)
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
      throw ArgumentError.value(classCode, 'classCode', 'Invalid GTC class code.');
    }
    if (normalized == state.selectedClassCode) return;
    await settingsCubit.changeGtcClassCode(normalized);
  }

  /// Changes the update interval in canonical minutes.
  Future<void> setInterval(int minutes) async {
    await settingsCubit.changeGtcIntervalMinutes(minutes);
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
      final syncState = await service.synchronize(classCode: classCode);
      if (isClosed) return;
      emit(
        state.copyWith(syncing: false, syncState: syncState, syncError: null),
      );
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

    if (intervalChanged || enabledChanged) {
      await _configureBackground();
    }
    if (settings.gtcEnabled &&
        settings.gtcClassCode.isNotEmpty &&
        (classChanged || enabledChanged)) {
      await syncNow();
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
