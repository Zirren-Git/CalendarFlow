/// Detection of entries that mark a non-teaching day rather than a lesson.
library;

import 'lesson.dart';

/// Text lines that the school uses to mark a day without scheduled lessons.
///
/// Skola24 renders public holidays and other non-teaching days as ordinary
/// lessons that span the whole school day. They are not lessons and must not
/// be imported into the calendar.
const Set<String> skola24NonLessonNames = <String>{
  'ledig',
  'raddag',
  'röd dag',
  'helgdag',
  'lovdag',
  'stängd',
  'stangd',
  'skollov',
  'studiedag',
  'skolavslutning',
};

/// Whether [lesson] marks a non-teaching day rather than a real lesson.
///
/// A day without lessons is reported as a single entry whose name is one of
/// the known day markers. Such entries are skipped during import.
bool isSkola24NonLesson(Skola24Lesson lesson) {
  final lines = lesson.trimmedTexts;
  if (lines.isEmpty) return true;
  final name = lines.first.toLowerCase().trim();
  if (skola24NonLessonNames.contains(name)) return true;

  // A non-teaching day spans the whole school day and has no teacher and no
  // room. Real lessons always carry at least one of those.
  final hasTeacherOrRoom = lines.length > 1;
  if (!hasTeacherOrRoom) {
    final minutes = lesson.end.difference(lesson.start).inMinutes;
    if (minutes >= 6 * 60) return true;
  }

  return false;
}
