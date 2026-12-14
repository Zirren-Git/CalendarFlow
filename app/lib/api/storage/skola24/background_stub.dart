/// No-op background hooks for platforms without closed-app Skola24
/// scheduling.
library;

const String skola24BackgroundTaskName = 'skola24ScheduleSync';
const String skola24BackgroundUniqueName = 'dev.flux.flow.skola24';

Future<void> initializeSkola24BackgroundSync() async {}

Future<void> configureSkola24BackgroundSync({
  required bool enabled,
  required int intervalMinutes,
}) async {}
