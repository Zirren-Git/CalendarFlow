/// Android and iOS background synchronization for the GTC schedule.
library;

import 'dart:io';

import 'package:flow/api/storage/db/database.dart';
import 'package:flow/api/storage/skola24/background_io.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'service.dart';

const String gtcBackgroundTaskName = 'gtcScheduleSync';
const String gtcBackgroundUniqueName = 'dev.flux.flow.gtc';

/// Initializes the native Workmanager bridge.
///
/// This is intentionally a no-op on desktop. Windows has no Workmanager
/// implementation, while Linux/macOS use the foreground scheduler.
Future<void> initializeGtcBackgroundSync() async {
  if (!_supportsBackgroundSync) return;
  await Workmanager().initialize(gtcCallbackDispatcher);
}

/// Registers or removes the periodic GTC background task.
Future<void> configureGtcBackgroundSync({
  required bool enabled,
  required int intervalMinutes,
}) async {
  if (!_supportsBackgroundSync) return;

  // The plugin registers its Android or iOS platform implementation before
  // the application calls this function.
  await _configureGtcBackgroundSync(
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
Future<void> configureGtcBackgroundSyncForTesting({
  required bool enabled,
  required int intervalMinutes,
  required WorkmanagerPlatform platform,
}) => _configureGtcBackgroundSync(
  enabled: enabled,
  intervalMinutes: intervalMinutes,
  platform: platform,
);

Future<void> _configureGtcBackgroundSync({
  required bool enabled,
  required int intervalMinutes,
  required WorkmanagerPlatform platform,
}) async {
  if (!enabled) {
    await platform.cancelByUniqueName(gtcBackgroundUniqueName);
    return;
  }

  // Android Workmanager does not support periodic intervals shorter than 15
  // minutes. The app's own minimum is one hour, but keeping this floor here
  // makes the platform contract explicit.
  final frequencyMinutes = intervalMinutes < 15 ? 15 : intervalMinutes;
  await platform.registerPeriodicTask(
    gtcBackgroundUniqueName,
    gtcBackgroundTaskName,
    frequency: Duration(minutes: frequencyMinutes),
    initialDelay: Duration(minutes: intervalMinutes),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}

/// Entry point invoked by Workmanager in a background Flutter engine.
///
/// One dispatcher serves every background import, so the task name decides
/// which import runs.
@pragma('vm:entry-point')
void gtcCallbackDispatcher() {
  Workmanager().executeTask((taskName, _) async {
    if (isSkola24BackgroundTaskName(taskName)) {
      return runSkola24BackgroundSync();
    }
    if (!isGtcBackgroundTaskName(taskName)) return true;
    return _runBackgroundSync();
  });
}

/// Whether [taskName] identifies a GTC background request.
///
/// Android forwards the registered task name. iOS periodic tasks use the
/// scheduler identifier, while the legacy background-fetch event uses the
/// Workmanager-specific task name.
bool isGtcBackgroundTaskName(String taskName) =>
    taskName == gtcBackgroundTaskName ||
    taskName == gtcBackgroundUniqueName ||
    taskName == Workmanager.iOSBackgroundTask;

Future<bool> _runBackgroundSync() async {
  DatabaseService? local;
  GtcClient? client;
  try {
    setupAPI();
    final preferences = await SharedPreferences.getInstance();
    final settings = FlowSettings.fromPrefs(preferences);
    if (!settings.gtcEnabled || settings.gtcClassCode.isEmpty) return true;

    local = DatabaseService(openDatabase);
    await local.setup('local');
    client = GtcClient();
    final service = GtcService(local, client: client);
    if (!await service.isDue(
      classCode: settings.gtcClassCode,
      intervalMinutes: settings.gtcIntervalMinutes,
    )) {
      return true;
    }

    await service.synchronize(classCode: settings.gtcClassCode);
    return true;
  } catch (_) {
    // Workmanager uses a false result to request an Android retry. The
    // persisted GTC retry state controls the next application-level attempt.
    return false;
  } finally {
    client?.close();
    await local?.db.close();
  }
}

bool get _supportsBackgroundSync => Platform.isAndroid || Platform.isIOS;
