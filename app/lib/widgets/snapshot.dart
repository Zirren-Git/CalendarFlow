import 'dart:convert';

/// One entry on the home screen, whichever widget shows it.
///
/// The widgets render native Android views, so this is the shape that crosses
/// the boundary: plain, flat, and free of anything Flutter-specific. [kind]
/// says where the entry came from, which lets a widget label it and colour it
/// without needing the whole item model.
class WidgetEntry {
  const WidgetEntry({
    required this.title,
    required this.start,
    this.end,
    this.location = '',
    this.kind = 'event',
    this.color,
    this.subtitle = '',
  });

  final String title;
  final DateTime start;
  final DateTime? end;
  final String location;

  /// Where this entry came from: event, lesson, test or alarm.
  final String kind;

  /// Subject colour from the school's timetable, as `#RRGGBB`.
  final String? color;

  /// Text after the title, such as a task note or period range.
  final String subtitle;

  /// Whether this entry has an end to count down to.
  bool get hasEnd => end != null;

  /// When this entry stops being current: its end, or its start if it has none,
  /// so an entry without a time is current for the whole of its day.
  DateTime get effectiveEnd => end ?? start;

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'start': start.millisecondsSinceEpoch,
    'end': end?.millisecondsSinceEpoch,
    'location': location,
    'kind': kind,
    'color': color,
    'subtitle': subtitle,
  };

  static WidgetEntry? fromJson(Map<String, Object?> json) {
    final start = json['start'];
    if (start is! int) return null;
    final end = json['end'];
    return WidgetEntry(
      title: (json['title'] as String?) ?? '',
      start: DateTime.fromMillisecondsSinceEpoch(start),
      end: end is int ? DateTime.fromMillisecondsSinceEpoch(end) : null,
      location: (json['location'] as String?) ?? '',
      kind: (json['kind'] as String?) ?? 'event',
      color: json['color'] as String?,
      subtitle: (json['subtitle'] as String?) ?? '',
    );
  }
}

/// Everything the widgets need, in one flat snapshot.
///
/// The snapshot is written after every change that can affect a widget and
/// read by the Android widget provider, so one write serves every widget
/// rather than each asking for its own slice. Nothing in here is a Flutter
/// object: it is all maps, strings and integers, which is what survives the
/// trip across the platform boundary.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.generatedAt,
    this.nextEvent,
    this.nextLesson,
    this.nextTest,
    this.nextAlarm,
    this.todayEvents = const [],
    this.todayLessons = const [],
    this.upcomingTests = const [],
    this.upcomingTasks = const [],
    this.freePeriods = const [],
  });

  /// When this snapshot was built, so a widget can say how fresh it is.
  final DateTime generatedAt;

  /// The next event, whatever its source, for the glance widget.
  final WidgetEntry? nextEvent;

  /// The next lesson of the timetable, which can be a different thing from the
  /// next event when the lessons are kept off the calendar.
  final WidgetEntry? nextLesson;

  /// The next examination from the school's schedule.
  final WidgetEntry? nextTest;

  /// The next alarm on the countdown.
  final WidgetEntry? nextAlarm;

  /// Today's events, in start order.
  final List<WidgetEntry> todayEvents;

  /// Today's lessons, in start order.
  final List<WidgetEntry> todayLessons;

  /// Tests over the coming weeks, in date order, for the tests widget.
  final List<WidgetEntry> upcomingTests;

  /// Tasks with a due time, soonest first, in date order.
  final List<WidgetEntry> upcomingTasks;

  /// Gaps between today's lessons, in start order.
  final List<WidgetEntry> freePeriods;

  /// How many tests [upcomingTests] was capped at, so the widget can say when
  /// it has more to show than it is showing.
  static const int maxUpcomingTests = 8;

  /// How many entries of today's events and lessons are kept, so a long day
  /// cannot make the snapshot unbounded.
  static const int maxTodayEntries = 12;

  bool get isEmpty =>
      nextEvent == null &&
      nextLesson == null &&
      nextTest == null &&
      nextAlarm == null &&
      todayEvents.isEmpty &&
      todayLessons.isEmpty &&
      upcomingTests.isEmpty &&
      upcomingTasks.isEmpty &&
      freePeriods.isEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
    'generatedAt': generatedAt.millisecondsSinceEpoch,
    'nextEvent': nextEvent?.toJson(),
    'nextLesson': nextLesson?.toJson(),
    'nextTest': nextTest?.toJson(),
    'nextAlarm': nextAlarm?.toJson(),
    'todayEvents': [for (final entry in todayEvents) entry.toJson()],
    'todayLessons': [for (final entry in todayLessons) entry.toJson()],
    'upcomingTests': [for (final entry in upcomingTests) entry.toJson()],
    'upcomingTasks': [for (final entry in upcomingTasks) entry.toJson()],
    'freePeriods': [for (final entry in freePeriods) entry.toJson()],
  };

  String encode() => jsonEncode(toJson());

  static WidgetSnapshot? decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      // A snapshot is a cache, so a truncated or half-written one is not an
      // error: the widgets fall back to their empty state.
      return null;
    }
    if (decoded is! Map<String, Object?>) return null;
    return WidgetSnapshot(
      generatedAt: DateTime.fromMillisecondsSinceEpoch(
        (decoded['generatedAt'] as int?) ?? 0,
      ),
      nextEvent: _entry(decoded['nextEvent']),
      nextLesson: _entry(decoded['nextLesson']),
      nextTest: _entry(decoded['nextTest']),
      nextAlarm: _entry(decoded['nextAlarm']),
      todayEvents: _entries(decoded['todayEvents']),
      todayLessons: _entries(decoded['todayLessons']),
      upcomingTests: _entries(decoded['upcomingTests']),
      upcomingTasks: _entries(decoded['upcomingTasks']),
      freePeriods: _entries(decoded['freePeriods']),
    );
  }

  static WidgetEntry? _entry(Object? raw) =>
      raw is Map<String, Object?> ? WidgetEntry.fromJson(raw) : null;

  static List<WidgetEntry> _entries(Object? raw) {
    if (raw is! List) return const [];
    final entries = <WidgetEntry>[];
    for (final item in raw) {
      if (item is! Map<String, Object?>) continue;
      final entry = WidgetEntry.fromJson(item);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }
}
