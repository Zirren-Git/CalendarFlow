import 'package:flow_skola24/flow_skola24.dart';

/// The small part of the Skola24 client used by the proxy.
abstract interface class Skola24Upstream {
  /// The school units that can be rendered.
  Future<List<Skola24School>> fetchUnits();

  /// The classes offered by the school.
  Future<List<Skola24Class>> fetchClasses();

  /// The lessons of one week of a class or person schedule.
  Future<Skola24RenderResult> fetchLessons({
    required Skola24SelectionType selectionType,
    required String selection,
    required int week,
    required int year,
  });
}

/// Adapts the shared flow_skola24 package to the proxy's upstream interface.
final class PackageSkola24Upstream implements Skola24Upstream {
  final String host;
  final String schoolName;
  final Skola24Client client;

  PackageSkola24Upstream({
    required this.host,
    required this.schoolName,
    Skola24Client? client,
  }) : client = client ?? Skola24Client();

  @override
  Future<List<Skola24School>> fetchUnits() async {
    final scope = await client.fetchScope(host, schoolName);
    final units = await client.fetchUnits(scope, host);
    if (units.isEmpty) {
      throw const FormatException('The Skola24 unit list was empty.');
    }
    return units;
  }

  @override
  Future<List<Skola24Class>> fetchClasses() async {
    final scope = await client.fetchScope(host, schoolName);
    final units = await client.fetchUnits(scope, host);
    if (units.isEmpty) {
      throw const FormatException('The Skola24 unit list was empty.');
    }
    final classes = await client.fetchClasses(scope, host, units.first.unitGuid);
    if (classes.isEmpty) {
      throw const FormatException('The Skola24 class list was empty.');
    }
    return classes;
  }

  @override
  Future<Skola24RenderResult> fetchLessons({
    required Skola24SelectionType selectionType,
    required String selection,
    required int week,
    required int year,
  }) async {
    final scope = await client.fetchScope(host, schoolName);
    final units = await client.fetchUnits(scope, host);
    if (units.isEmpty) {
      throw const FormatException('The Skola24 unit list was empty.');
    }
    final years = await client.fetchSchoolYears(scope, host);
    if (years.isEmpty) {
      throw const FormatException('The Skola24 school year list was empty.');
    }

    final upstreamSelection = selectionType == Skola24SelectionType.person
        ? await client.fetchPersonSignature(scope, selection)
        : selection;

    return client.fetchLessons(
      scope: scope,
      host: host,
      unitGuid: units.first.unitGuid,
      schoolYearGuid: years.first.guid,
      selectionType: selectionType,
      selection: upstreamSelection,
      week: week,
      year: year,
    );
  }

  void close() => client.close();
}
