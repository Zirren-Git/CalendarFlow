/// Android and iOS background synchronization for the Skola24 schedule.
library;

import 'dart:io';

import 'package:flow/api/storage/db/database.dart';
import 'package:flow/api/storage/skola24/client.dart';
import 'package:flow/api/storage/skola24/selection.dart';
import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

const String skola24BackgroundTaskName = 'skola24ScheduleSync';
const String skola24BackgroundUniqueName = 'dev.flux.flow.skola24';

/// Initializes the native Workmanager bridge.
///
/// This is intentionally a no-op on desktop. Windows has no Workmanager
/// implementation, while Linux/macOS use the foreground scheduler.
///
/// The GTC import initializes the bridge, because one dispatcher serves both
/// imports. This function only makes sure that the bridge is ready when the
/// GTC import is not used at all.
Future<void> initializeSkola24BackgroundSync() async {
  if (!_supportsBackgroundSync) return;
  await Workmanager().initialize(skola24CallbackDispatcher);
}

/// Registers or removes the periodic Skola24 background task.
Future<void> configureSkola24BackgroundSync({
  required bool enabled,
  required int intervalMinutes,
}) async {
  if (!_supportsBackgroundSync) return;

  await _configureSkola24BackgroundSync(
    enabled: enabled,
    intervalMinutes: intervalMinutes,
    platform: WorkmanagerPlatform.instance,
  );
}

/// Registers or removes the periodic task against an explicit platform.
///
/// This entry point exists so the cancellation and scheduling contract can be
/// verified without running the test on an Android or iOS device.
@visibleForTesting
Future<void> configureSkola24BackgroundSyncForTesting({
  required bool enabled,
  required int intervalMinutes,
  required WorkmanagerPlatform platform,
}) => _configureSkola24BackgroundSync(
  enabled: enabled,
  intervalMinutes: intervalMinutes,
  platform: platform,
);

Future<void> _configureSkola24BackgroundSync({
  required bool enabled,
  required int intervalMinutes,
  required WorkmanagerPlatform platform,
}) async {
  if (!enabled) {
    await platform.cancelByUniqueName(skola24BackgroundUniqueName);
    return;
  }

  // Android Workmanager does not support periodic intervals shorter than 15
  // minutes. The app's own minimum is one hour, but keeping this floor here
  // makes the platform contract explicit.
  final frequencyMinutes = intervalMinutes < 15 ? 15 : intervalMinutes;
  await platform.registerPeriodicTask(
    skola24BackgroundUniqueName,
    skola24BackgroundTaskName,
    frequency: Duration(minutes: frequencyMinutes),
    initialDelay: Duration(minutes: intervalMinutes),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}

/// Entry point invoked by Workmanager in a background Flutter engine.
///
/// The dispatcher of the GTC import handles the Skola24 task as well, so this
/// function forwards to it.
@pragma('vm:entry-point')
void skola24CallbackDispatcher() {
  Workmanager().executeTask((taskName, _) async {
    if (!isSkola24BackgroundTaskName(taskName)) return true;
    return runSkola24BackgroundSync();
  });
}

/// Whether [taskName] identifies a Skola24 background request.
bool isSkola24BackgroundTaskName(String taskName) =>
    taskName == skola24BackgroundTaskName ||
    taskName == skola24BackgroundUniqueName;

/// Runs the Skola24 import in the background.
///
/// The function is shared with the GTC background dispatcher so that one
/// Workmanager callback serves both imports.
Future<bool> runSkola24BackgroundSync() async {
  DatabaseService? local;
  try {
    setupAPI();
    final preferences = await SharedPreferences.getInstance();
    final settings = FlowSettings.fromPrefs(preferences);
    if (!settings.skola24Enabled) return true;

    final scope = settings.skola24PersonId.isNotEmpty
        ? settings.skola24PersonId
        : settings.skola24ClassCode;
    if (scope.isEmpty) return true;

    local = DatabaseService(openDatabase);
    await local.setup('local');
    final client = createSkola24Client();
    final service = Skola24Service(local, client: client);
    try {
      if (!await service.isDue(
        scope: scope,
        intervalMinutes: settings.skola24IntervalMinutes,
      )) {
        return true;
      }

      final selection = settings.skola24PersonId.isNotEmpty
          ? Skola24Selection.person(scope: scope)
          : await _resolveClassSelection(service, scope);
      if (selection == null) {
        return true;
      }

      await service.synchronize(
        selection: selection,
        weeksAhead: settings.skola24WeeksAhead,
        weeksBehind: settings.skola24WeeksBehind,
        // The same excluded lessons the foreground sync uses, so a background
        // run also leaves them out of the calendar.
        excludedLessonGuids: settings.skola24HiddenLessons.toSet(),
      );
      return true;
    } finally {
      service.close();
    }
  } catch (_) {
    // Workmanager uses a false result to request an Android retry. The
    // persisted Skola24 retry state controls the next application-level
    // attempt.
    return false;
  } finally {
    await local?.db.close();
  }
}

/// Resolves the upstream guid of the selected class.
Future<Skola24Selection?> _resolveClassSelection(
  Skola24Service service,
  String scope,
) async {
  final classes = await service.fetchClasses();
  for (final item in classes) {
    if (item.groupName == scope || item.groupGuid == scope) {
      return Skola24Selection.class_(
        classGuid: item.groupGuid,
        className: item.groupName,
      );
    }
  }
  return null;
}

bool get _supportsBackgroundSync => Platform.isAndroid || Platform.isIOS;
