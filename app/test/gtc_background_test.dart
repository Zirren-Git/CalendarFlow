import 'package:flow/api/storage/gtc/background_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workmanager/workmanager.dart';

void main() {
  test('recognizes Android and iOS GTC background task identifiers', () {
    expect(isGtcBackgroundTaskName(gtcBackgroundTaskName), isTrue);
    expect(isGtcBackgroundTaskName(gtcBackgroundUniqueName), isTrue);
    expect(isGtcBackgroundTaskName(Workmanager.iOSBackgroundTask), isTrue);
  });

  test('ignores unrelated background task identifiers', () {
    expect(isGtcBackgroundTaskName('another-task'), isFalse);
    expect(isGtcBackgroundTaskName(''), isFalse);
  });

  test(
    'cancels the unique GTC task when background sync is disabled',
    () async {
      final platform = _FakeWorkmanagerPlatform();

      await configureGtcBackgroundSyncForTesting(
        enabled: false,
        intervalMinutes: 1440,
        platform: platform,
      );

      expect(platform.cancelledUniqueName, gtcBackgroundUniqueName);
      expect(platform.registerCalls, 0);
    },
  );

  test(
    'registers a connected periodic task with the selected interval',
    () async {
      final platform = _FakeWorkmanagerPlatform();

      await configureGtcBackgroundSyncForTesting(
        enabled: true,
        intervalMinutes: 360,
        platform: platform,
      );

      expect(platform.registerCalls, 1);
      expect(platform.registeredUniqueName, gtcBackgroundUniqueName);
      expect(platform.registeredTaskName, gtcBackgroundTaskName);
      expect(platform.frequency, const Duration(hours: 6));
      expect(platform.initialDelay, const Duration(hours: 6));
      expect(platform.constraints?.networkType, NetworkType.connected);
      expect(platform.existingWorkPolicy, ExistingPeriodicWorkPolicy.update);
    },
  );

  test('enforces the platform minimum periodic frequency', () async {
    final platform = _FakeWorkmanagerPlatform();

    await configureGtcBackgroundSyncForTesting(
      enabled: true,
      intervalMinutes: 1,
      platform: platform,
    );

    expect(platform.frequency, const Duration(minutes: 15));
    expect(platform.initialDelay, const Duration(minutes: 1));
  });
}

final class _FakeWorkmanagerPlatform extends WorkmanagerPlatform {
  int registerCalls = 0;
  String? cancelledUniqueName;
  String? registeredUniqueName;
  String? registeredTaskName;
  Duration? frequency;
  Duration? initialDelay;
  Constraints? constraints;
  ExistingPeriodicWorkPolicy? existingWorkPolicy;

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {
    cancelledUniqueName = uniqueName;
  }

  @override
  Future<void> registerPeriodicTask(
    String uniqueName,
    String taskName, {
    Duration? frequency,
    Duration? flexInterval,
    Map<String, dynamic>? inputData,
    Duration? initialDelay,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    BackoffPolicy? backoffPolicy,
    Duration? backoffPolicyDelay,
    String? tag,
    ForegroundServiceConfig? foregroundServiceConfig,
  }) async {
    registerCalls += 1;
    registeredUniqueName = uniqueName;
    registeredTaskName = taskName;
    this.frequency = frequency;
    this.initialDelay = initialDelay;
    this.constraints = constraints;
    this.existingWorkPolicy = existingWorkPolicy;
  }
}
