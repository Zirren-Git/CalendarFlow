import 'package:dart_mappable/dart_mappable.dart';
import 'package:flow_api/models/event/item/model.dart';

import 'dart:typed_data';

import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/models/model.dart';


part 'filter.mapper.dart';

@MappableClass()
class CalendarFilter with CalendarFilterMappable {
  final List<EventStatus> hiddenStatuses;
  final List<CalendarItemCategory> hiddenCategories;
  final String? source;
  final Uint8List? group;
  final Uint8List? event;
  final Uint8List? resource;
  final bool past;

  const CalendarFilter({
    this.hiddenStatuses = const [EventStatus.draft, EventStatus.cancelled],
    this.hiddenCategories = const [],
    this.source,
    this.group,
    this.event,
    this.past = false,
    this.resource,
  });

  List<Uint8List>? get resources => resource != null ? [resource!] : null;
  List<Uint8List>? get groups => group != null ? [group!] : null;

  /// The categories that are shown, or null when every category is shown.
  ///
  /// The filter hides categories instead of selecting them, so that a new
  /// category is visible by default rather than silently filtered away. An
  /// event without a category is always shown: it is something the user added
  /// themselves, and there is no filter to hide it, so hiding one of the two
  /// categories must not make those events disappear.
  List<CalendarItemCategory>? get visibleCategories {
    if (hiddenCategories.isEmpty) return null;
    return CalendarItemCategory.values
        .where((category) => !hiddenCategories.contains(category))
        .toList(growable: false);
  }

  SourcedModel<Uint8List>? get sourceEvent => event != null && source != null
      ? SourcedModel<Uint8List>(source!, event!)
      : null;

  CalendarFilter removeGroup() => copyWith(
    group: null,
    source: event != null || resource != null ? source : null,
  );
  CalendarFilter removeEvent() => copyWith(
    event: null,
    source: group != null || resource != null ? source : null,
  );
  CalendarFilter removeResource() => copyWith(
    resource: null,
    source: group != null || event != null ? source : null,
  );
}

