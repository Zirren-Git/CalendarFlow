/// One scheduled lesson and its absolute times.
library;

/// Matches a `#RRGGBB` colour.
///
/// The upstream colour arrives in this form. A malformed value is dropped
/// rather than guessed at, because the calendar cannot render anything else.
final _hexColor = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// Normalizes an upstream colour to `#RRGGBB`.
///
/// Returns null when the value is absent or not a six-digit hex colour, so the
/// caller falls back to the colour of the item's category.
String? normalizeSkola24Color(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  if (!_hexColor.hasMatch(trimmed)) return null;
  return '#${trimmed.substring(1).toUpperCase()}';
}

/// Colour of each lesson box of one render response.
///
/// The colours are returned in a separate array, so a colour can only be
/// matched to a lesson through the `lessonGuids` of the box that covers it.
/// A box that covers several lessons paints all of them in the same colour.
final class Skola24RenderColors {
  const Skola24RenderColors._(this.byGuid);

  /// Mapping from a lesson `guidId` to its `#RRGGBB` colour.
  final Map<String, String> byGuid;

  /// Parses the `boxList` of a render response.
  static Skola24RenderColors fromJson(Object? json) {
    final byGuid = <String, String>{};
    if (json is! List) return Skola24RenderColors._(byGuid);
    for (final entry in json) {
      if (entry is! Map) continue;
      if (entry['type'] != 'Lesson') continue;
      final color = normalizeSkola24Color(entry['bColor']);
      if (color == null) continue;
      final lessonGuids = entry['lessonGuids'];
      if (lessonGuids is! List) continue;
      for (final guid in lessonGuids) {
        if (guid is String && guid.isNotEmpty) byGuid[guid] = color;
      }
    }
    return Skola24RenderColors._(byGuid);
  }

  /// The colour of [guid], or null when it is unknown.
  String? operator [](String guid) => byGuid[guid];

  /// Whether any colour was found.
  bool get isEmpty => byGuid.isEmpty;
}

/// A single occurrence of a lesson on one date.
///
/// The upstream `lessonInfo` entry carries a weekday and a time of day but
/// no calendar date. [fromJson] therefore takes the Monday of the rendered
/// week and combines it with the weekday and the times.
final class Skola24Lesson {
  const Skola24Lesson({
    required this.guidId,
    required this.texts,
    required this.start,
    required this.end,
    required this.dayOfWeekNumber,
    this.blockName = '',
    this.color,
  });

  /// Stable identity of this lesson in the upstream system.
  final String guidId;

  /// Text lines in source order: name, teacher, location.
  final List<String> texts;

  /// Start of the lesson, including its date.
  final DateTime start;

  /// End of the lesson, including its date.
  final DateTime end;

  /// ISO day of week: 1 is Monday through 5 is Friday.
  final int dayOfWeekNumber;

  /// Name of the block this lesson belongs to, when the school uses blocks.
  final String blockName;

  /// Colour of the lesson on the school's own timetable as `#RRGGBB`, or null
  /// when the upstream response does not carry one.
  ///
  /// Skola24 paints every subject in its own colour. The colour comes from the
  /// `boxList` of the render response, where each box lists the
  /// `lessonGuids` it covers.
  final String? color;

  /// Text lines without surrounding blank padding, in source order.
  List<String> get trimmedTexts =>
      texts.map((text) => text.trim()).where((text) => text.isNotEmpty).toList(
        growable: false,
      );

  /// The first non-empty text line, usually the subject name.
  String? get name => trimmedTexts.isEmpty ? null : trimmedTexts.first;

  /// The second non-empty text line, usually the teacher.
  String? get teacher => trimmedTexts.length > 1 ? trimmedTexts[1] : null;

  /// The third non-empty text line, usually the room.
  String? get location => trimmedTexts.length > 2 ? trimmedTexts[2] : null;

  /// The date of the lesson, without a time component.
  DateTime get date => DateTime(start.year, start.month, start.day);

  /// Parses an entry of the `lessonInfo` array of a render response.
  ///
  /// [weekStart] must be the Monday of the rendered week. The upstream text
  /// lines arrive as `texts`, the weekday as `dayOfWeekNumber` (1 is
  /// Monday), and the times as `timeStart` and `timeEnd` in `HH:mm:ss` form.
  /// [colors] maps a `guidId` to the colour of the lesson box that covers it;
  /// see [Skola24RenderColors.fromJson]. It may be omitted, in which case the
  /// lesson carries no colour.
  static Skola24Lesson? fromJson(
    Object? json, {
    required DateTime weekStart,
    Map<String, String> colors = const {},
  }) {
    if (json is! Map) return null;
    final guid = json['guidId'];
    if (guid is! String || guid.isEmpty) return null;

    final texts = <String>[];
    final rawTexts = json['texts'];
    if (rawTexts is List) {
      for (final value in rawTexts) {
        if (value is String) texts.add(value);
      }
    }

    final day = json['dayOfWeekNumber'];
    if (day is! int || day < 1 || day > 7) return null;

    final startTime = _parseTimeOfDay(json['timeStart']);
    final endTime = _parseTimeOfDay(json['timeEnd']);
    if (startTime == null || endTime == null) return null;

    final date = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + (day - 1),
    );

    final blockName = json['blockName'];

    return Skola24Lesson(
      guidId: guid,
      texts: texts,
      start: DateTime(date.year, date.month, date.day, startTime.$1, startTime.$2),
      end: DateTime(date.year, date.month, date.day, endTime.$1, endTime.$2),
      dayOfWeekNumber: day,
      blockName: blockName is String ? blockName : '',
      color: normalizeSkola24Color(colors[guid]),
    );
  }

  /// Parses an `HH:mm` or `HH:mm:ss` time of day.
  ///
  /// Returns the hour and minute, or `null` when the value is malformed.
  static (int, int)? _parseTimeOfDay(Object? value) {
    if (value is! String) return null;
    final parts = value.split(':');
    if (parts.length < 2 || parts.length > 3) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return (hour, minute);
  }
}
