import 'package:flow_gtc/flow_gtc.dart';
import 'package:flow_skola24/flow_skola24.dart';

/// Uses the shared package's public JSON serialization at the API boundary.
Map<String, Object?> classToJson(GtcClass item) => item.toJson();

Map<String, Object?> activityToJson(GtcActivity activity) => activity.toJson();

Map<String, Object?> scheduleItemToJson(GtcScheduleItem item) => item.toJson();

Map<String, Object?> scheduleToJson(GtcSchedule schedule) => schedule.toJson();

/// Serializes a Skola24 class.
Map<String, Object?> skola24ClassToJson(Skola24Class item) => <String, Object?>{
  'groupGuid': item.groupGuid,
  'groupName': item.groupName,
};

/// Serializes a Skola24 lesson.
Map<String, Object?> skola24LessonToJson(Skola24Lesson item) =>
    <String, Object?>{
      'guidId': item.guidId,
      'texts': item.texts,
      'name': item.name,
      'teacher': item.teacher,
      'location': item.location,
      'dayOfWeekNumber': item.dayOfWeekNumber,
      'start': item.start.toIso8601String(),
      'end': item.end.toIso8601String(),
      'blockName': item.blockName,
      if (item.color != null) 'color': item.color,
    };

/// Serializes a Skola24 render result.
Map<String, Object?> skola24RenderToJson(Skola24RenderResult result) =>
    <String, Object?>{
      'lessons': [for (final lesson in result.lessons) skola24LessonToJson(lesson)],
      'lastPublished': result.lastPublished?.toIso8601String(),
      'validationMessages': result.validationMessages,
    };
