// M3 of the Planner plan: the CalDAV read path parses in Rust.
//
// `flow_core` turns a multistatus REPORT body into href/etag/calendar-data
// entries and each calendar payload into structured items/notes. This adapter
// maps the Rust structs onto the *existing* Dart models (`FixedCalendarItem`,
// `RepeatingCalendarItem`, `Note`, ...), so the stored database rows stay
// identical to the pre-Rust behaviour. HTTP and `import()` stay in
// `caldav.dart`.
import 'dart:typed_data';
import 'dart:convert';
import 'package:flow_api/models/cached.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/models/extra.dart';
import 'package:flow_api/models/note/model.dart';
import 'package:flow_api/services/database.dart';

import '../../../rust/ical.dart' as r;
import '../../../rust/rust_api.dart' as rust;

DateTime? _toDateTime(r.IcalDateTime? dt) => dt == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch(dt.epochMs.toInt(), isUtc: dt.isUtc);

EventStatus _eventStatus(String status) => switch (status) {
  'tentative' => EventStatus.draft,
  'cancelled' => EventStatus.cancelled,
  _ => EventStatus.confirmed,
};

NoteStatus _noteStatus(String status) => switch (status) {
  'done' => NoteStatus.done,
  'in_progress' => NoteStatus.inProgress,
  _ => NoteStatus.todo,
};

RepeatType _repeatType(int freq) => switch (freq) {
  1 => RepeatType.weekly,
  2 => RepeatType.monthly,
  3 => RepeatType.yearly,
  _ => RepeatType.daily,
};

CalendarItem _item(r.IcalItem item, Uint8List eventId) {
  final rule = item.rrule;
  if (rule == null) {
    return FixedCalendarItem(
      eventId: eventId,
      name: item.name,
      description: item.description,
      location: item.location,
      start: _toDateTime(item.start),
      end: _toDateTime(item.end),
      status: _eventStatus(item.status),
    );
  }
  // The Dart converter deduplicated and sorted exceptions; keep that exact
  // order so stored rows match.
  final exceptions =
      (item.exdates.map((e) => e.toInt()).toSet().toList()..sort());
  return RepeatingCalendarItem(
    id: createUniqueUint8List(),
    eventId: eventId,
    name: item.name,
    description: item.description,
    location: item.location,
    start: _toDateTime(item.start),
    end: _toDateTime(item.end),
    status: _eventStatus(item.status),
    repeatType: _repeatType(rule.freq.toInt()),
    interval: rule.interval.toInt(),
    variation: switch (rule.freq.toInt()) {
      1 => RepeatingCalendarItem.encodeWeeklyWeekdays(rule.byWeekDays),
      2 => RepeatingCalendarItem.encodeMonthlyMonthDays(rule.byMonthDays),
      _ => 0,
    },
    count: rule.count.toInt(),
    until: _toDateTime(rule.until),
    exceptions: exceptions,
  );
}

Note _note(r.IcalNote note, Uint8List notebookId) => Note(
  notebookId: notebookId,
  name: note.name,
  description: note.description,
  status: _noteStatus(note.status),
  priority: note.priority.toInt(),
);

/// Parses a multistatus REPORT body and builds the same `CachedData` the old
/// `ICalConverter` loop produced. Returns null when the body holds no
/// usable response.
Future<CachedData?> syncDataFromReport(String xmlText) async {
  final entries = await rust.parseReport(xml: xmlText);
  if (entries.isEmpty) return null;

  final events = <Event>[];
  final notebooks = <Notebook>[];
  final items = <CalendarItem>[];
  final notes = <Note>[];

  for (final entry in entries) {
    final href = entry.href;
    final name = href.substring(href.lastIndexOf('/') + 1);
    final id = createUniqueUint8List();
    final event = Event(name: name, id: id)
        .addExtra(CalDavExtraProperties(etag: entry.etag, path: href));
    if (event == null) continue;
    events.add(event);
    notebooks.add(Notebook(id: id, name: name));

    final doc = await rust.parseIcal(text: entry.calendarData);
    for (final item in doc.items) {
      items.add(_item(item, id));
    }
    for (final note in doc.notes) {
      notes.add(_note(note, id));
    }
  }

  return CachedData(
    events: events,
    items: items,
    notes: notes,
    notebooks: notebooks,
  );
}
/// The static calendar-query REPORT body, now owned by Rust.
Future<String> calendarQueryBody() => rust.calendarQueryBody();

/// M4: outgoing VCALENDAR payload, formatted by the Rust core. Dart only
/// serialises the current `CachedData`; the offline request queue stays in
/// `caldav.dart`, so the server receives identical payloads.
Future<String> writeCalendarBody(
  Event? event,
  List<CalendarItem> items,
  List<Note> notes,
) async {
  final payload = jsonEncode({
    'name': event?.name,
    'items': items.map(_itemPayload).toList(),
    'notes': notes.map(_notePayload).toList(),
  });
  return rust.writeCalendar(payload: payload);
}

Map<String, Object?> _itemPayload(CalendarItem item) {
  final rec = item is RepeatingCalendarItem ? item : null;
  return {
    'name': item.name,
    'description': item.description,
    'location': item.location,
    'start_ms': item.start?.millisecondsSinceEpoch,
    'end_ms': item.end?.millisecondsSinceEpoch,
    'status': switch (item.status) {
      EventStatus.draft => 'tentative',
      EventStatus.cancelled => 'cancelled',
      _ => 'confirmed',
    },
    'repeating': rec != null,
    'freq': rec == null
        ? null
        : switch (rec.repeatType) {
            RepeatType.daily => 0,
            RepeatType.weekly => 1,
            RepeatType.monthly => 2,
            RepeatType.yearly => 3,
          },
    'interval': rec?.interval,
    'count': rec?.count,
    'until_ms': rec?.until?.millisecondsSinceEpoch,
    'weekdays': rec != null && rec.repeatType == RepeatType.weekly
        ? rec.weeklyVariationWeekdays
        : const <int>[],
    'month_days': rec != null && rec.repeatType == RepeatType.monthly
        ? rec.monthlyVariationMonthDays
        : const <int>[],
    'exceptions': rec?.exceptions ?? const <int>[],
  };
}

Map<String, Object?> _notePayload(Note note) => {
  'name': note.name,
  'description': note.description,
  'status': switch (note.status) {
    NoteStatus.done => 'done',
    NoteStatus.inProgress => 'in_progress',
    _ => 'todo',
  },
  'priority': note.priority,
};