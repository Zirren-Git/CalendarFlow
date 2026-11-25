/// No-op background hooks for platforms without closed-app GTC scheduling.
library;

const String gtcBackgroundTaskName = 'gtcScheduleSync';
const String gtcBackgroundUniqueName = 'dev.linwood.flow.gtc';

Future<void> initializeGtcBackgroundSync() async {}

Future<void> configureGtcBackgroundSync({
  required bool enabled,
  required int intervalMinutes,
}) async {}
