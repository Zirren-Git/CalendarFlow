/// Domain models for the Skola24 schedule viewer.
library;

/// A school offering schedules through Skola24.
final class Skola24School {
  const Skola24School({required this.unitGuid, required this.unitId});

  /// Guid used by every timetable API call.
  final String unitGuid;

  /// Display name of the school.
  final String unitId;

  /// Parse target of a `getTimetableViewerUnits` response.
  static Skola24School? fromJson(Object? json) {
    if (json is! Map) return null;
    final guid = json['unitGuid'];
    final id = json['unitId'];
    if (guid is! String || id is! String || guid.isEmpty) return null;
    return Skola24School(unitGuid: guid, unitId: id);
  }
}

/// One class offered by a school.
final class Skola24Class {
  const Skola24Class({required this.groupGuid, required this.groupName});

  /// Guid used as the render selection for this class.
  final String groupGuid;

  /// Display name of the class.
  final String groupName;

  static Skola24Class? fromJson(Object? json) {
    if (json is! Map) return null;
    final guid = json['groupGuid'];
    final name = json['groupName'];
    if (guid is! String || name is! String || guid.isEmpty || name.isEmpty) {
      return null;
    }
    return Skola24Class(groupGuid: guid, groupName: name);
  }
}

/// The school year a schedule belongs to.
final class Skola24SchoolYear {
  const Skola24SchoolYear({
    required this.guid,
    required this.name,
    this.from,
    this.to,
  });

  final String guid;
  final String name;

  /// First day of the school year.
  final DateTime? from;

  /// Last day of the school year.
  final DateTime? to;

  static Skola24SchoolYear? fromJson(Object? json) {
    if (json is! Map) return null;
    final guid = json['guid'];
    if (guid is! String || guid.isEmpty) return null;
    final name = json['name'];
    final from = json['from'];
    final to = json['to'];
    return Skola24SchoolYear(
      guid: guid,
      name: name is String ? name : '',
      from: from is String ? DateTime.tryParse(from) : null,
      to: to is String ? DateTime.tryParse(to) : null,
    );
  }
}