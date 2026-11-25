import 'package:flow_gtc/flow_gtc.dart';

/// Uses the shared package's public JSON serialization at the API boundary.
Map<String, Object?> classToJson(GtcClass item) => item.toJson();

Map<String, Object?> activityToJson(GtcActivity activity) => activity.toJson();

Map<String, Object?> scheduleItemToJson(GtcScheduleItem item) => item.toJson();

Map<String, Object?> scheduleToJson(GtcSchedule schedule) => schedule.toJson();
