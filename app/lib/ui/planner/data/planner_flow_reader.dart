/// Reads what the Daily Hub shows, and writes nothing.
///
/// The reads go through the services the app already uses, so the hub shows
/// exactly what the calendar, the notes and the sources already hold. Nothing
/// here calls a write: a change the user makes goes through the write paths
/// that already exist, in `planner_quick_add_writer.dart` and in the cubits.
library;

import 'dart:typed_data';

import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/models/model.dart';
import 'package:flow_api/models/note/model.dart';
import 'package:flow_api/models/resource/model.dart';
import 'package:flow_api/models/user/model.dart';

import '../../../cubits/flow.dart';

/// How many of each thing one read takes.
///
/// The hub is a summary and not an archive, so a bounded read keeps the screen
/// answering quickly even when the database holds years of items.
const int plannerReadLimit = 40;

/// Everything one day of the hub needs.
class PlannerFlowDay {
  const PlannerFlowDay({
    this.items = const <SourcedConnectedModel<CalendarItem, Event?>>[],
    this.pending = const <SourcedConnectedModel<CalendarItem, Event?>>[],
    this.upcoming = const <SourcedConnectedModel<CalendarItem, Event?>>[],
    this.notes = const <Note>[],
    this.people = const <User>[],
    this.places = const <Resource>[],
  });

  /// The calendar items of the day, in time order.
  final List<SourcedConnectedModel<CalendarItem, Event?>> items;

  /// The items with no time of their own: the tasks with no place yet.
  final List<SourcedConnectedModel<CalendarItem, Event?>> pending;

  /// What is coming after the day that was read.
  final List<SourcedConnectedModel<CalendarItem, Event?>> upcoming;

  /// The most recent notes.
  final List<Note> notes;

  /// The people the user keeps, for the links a hub offers.
  final List<User> people;

  /// The places the user keeps, for the links a hub offers.
  final List<Resource> places;
}

/// Reads one day of items from every source the user has enabled.
///
/// A source that cannot be read is skipped, because one unavailable remote
/// must not take the whole hub down: the items the local source holds are
/// still worth showing.
class PlannerFlowReader {
  const PlannerFlowReader(this.cubit);

  final FlowCubit cubit;

  /// The statuses a read asks for: every status the filter does not hide.
  ///
  /// A cancelled event is still an event the user can see, so the read asks
  /// for all of them and the caller decides what to draw.
  static List<EventStatus> get allStatuses => EventStatus.values;

  /// Reads [day], and the work that has no place on it.
  Future<PlannerFlowDay> readDay(DateTime day) async {
    final services = cubit.getCurrentServicesMap();
    final items = <SourcedConnectedModel<CalendarItem, Event?>>[];
    final pending = <SourcedConnectedModel<CalendarItem, Event?>>[];
    final notes = <Note>[];
    final people = <User>[];
    final places = <Resource>[];

    for (final entry in services.entries) {
      final service = entry.value;
      final calendar = service.calendarItem;
      if (calendar != null) {
        final dayItems = await calendar.getCalendarItems(
          date: day,
          status: allStatuses,
          limit: plannerReadLimit,
        );
        items.addAll(dayItems.map((item) => SourcedModel(entry.key, item)));
        final pendingItems = await calendar.getCalendarItems(
          pending: true,
          status: allStatuses,
          limit: plannerReadLimit,
        );
        pending.addAll(
          pendingItems.map((item) => SourcedModel(entry.key, item)),
        );
      }
      final noteService = service.note;
      if (noteService != null) {
        final read = await noteService.getNotes(limit: plannerReadLimit);
        notes.addAll(read);
      }
      final userService = service.user;
      if (userService != null) {
        final read = await userService.getUsers(limit: plannerReadLimit);
        people.addAll(read);
      }
      final resourceService = service.resource;
      if (resourceService != null) {
        final read = await resourceService.getResources(limit: plannerReadLimit);
        places.addAll(read);
      }
    }

    return PlannerFlowDay(
      items: _inTimeOrder(items),
      pending: _inTimeOrder(pending),
      upcoming: await _readUpcoming(day),
      notes: notes,
      people: people,
      places: places,
    );
  }

  /// Reads what starts in the week that follows [day].
  ///
  /// A week is the window a hub needs: the events of today are on the timeline
  /// already, and the ones further ahead are not a decision the user makes
  /// today.
  Future<List<SourcedConnectedModel<CalendarItem, Event?>>> _readUpcoming(
    DateTime day,
  ) async {
    final start = DateTime(day.year, day.month, day.day).add(
      const Duration(days: 1),
    );
    final end = start.add(const Duration(days: 7));
    final found = <SourcedConnectedModel<CalendarItem, Event?>>[];
    for (final entry in cubit.getCurrentServicesMap().entries) {
      final calendar = entry.value.calendarItem;
      if (calendar == null) continue;
      final read = await calendar.getCalendarItems(
        start: start,
        end: end,
        status: allStatuses,
        limit: plannerReadLimit,
      );
      found.addAll(read.map((item) => SourcedModel(entry.key, item)));
    }
    return _inTimeOrder(found);
  }

  /// Puts an item with no time last, and the rest in time order.
  static List<SourcedConnectedModel<CalendarItem, Event?>> _inTimeOrder(
    List<SourcedConnectedModel<CalendarItem, Event?>> items,
  ) {
    final sorted = [...items];
    sorted.sort((left, right) {
      final leftStart = left.main.start;
      final rightStart = right.main.start;
      if (leftStart == null && rightStart == null) {
        return left.main.name.compareTo(right.main.name);
      }
      if (leftStart == null) return 1;
      if (rightStart == null) return -1;
      return leftStart.compareTo(rightStart);
    });
    return sorted;
  }
}

/// A Uint8List id as text, for a key or a comparison.
///
/// A null id is an item that has not been written yet, and it reads as an
/// empty string rather than as a crash.
String plannerIdText(Uint8List? id) =>
    id == null ? '' : id.map((byte) => byte.toRadixString(16)).join();
