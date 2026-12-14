/// HTTP client for the Skola24 schedule viewer.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'lesson.dart';
import 'school.dart';
import 'scope.dart';
import 'week.dart';

/// Which kind of schedule to render.
enum Skola24SelectionType {
  /// A class schedule, selected by the class group guid.
  classGuid(0),

  /// A person's schedule, selected by an encrypted ID signature.
  person(4);

  /// Value sent to the API as `selectionType`.
  final int apiValue;
  const Skola24SelectionType(this.apiValue);
}

/// Result of one render call.
final class Skola24RenderResult {
  const Skola24RenderResult({
    required this.lessons,
    this.blockInfo = const {},
    this.lastPublished,
    this.validationMessages = const [],
  });

  /// Lessons of the requested week, in source order.
  final List<Skola24Lesson> lessons;

  /// Extra information about blocks, keyed by block name.
  final Map<String, String> blockInfo;

  /// When the school last published this schedule.
  final DateTime? lastPublished;

  /// Validation messages returned by the API, for example `Felaktigt ID`.
  final List<String> validationMessages;

  bool get hasError => validationMessages.isNotEmpty;
}

/// Thrown when the Skola24 API cannot be used.
class Skola24Exception implements Exception {
  const Skola24Exception(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => 'Skola24Exception: $message';
}

/// Common contract for clients that can fetch Skola24 schedules.
///
/// The interface exposes the operations the application needs. It exists so
/// that the import can be tested without reaching the live service.
abstract interface class Skola24ScheduleClient {
  /// Whether the client resolves the school configuration itself.
  ///
  /// The direct client reads the scope, the school unit, and the school year
  /// from the Skola24 API. A proxy client holds that configuration itself and
  /// does not expose it, so the caller must not require it.
  bool get resolvesSchoolConfiguration => false;

  /// Reads the API scope from the widget page of one school.
  Future<String> fetchScope(String host, String schoolName);

  /// The school units that can be rendered.
  Future<List<Skola24School>> fetchUnits(String scope, String host);

  /// The school years that can be rendered.
  Future<List<Skola24SchoolYear>> fetchSchoolYears(String scope, String host);

  /// Every class offered by one school.
  Future<List<Skola24Class>> fetchClasses(
    String scope,
    String host,
    String unitGuid,
  );

  /// Encrypts a personal ID into the signature the render call expects.
  Future<String> fetchPersonSignature(String scope, String id);

  /// Renders every week that overlaps [from] and [to].
  Future<Skola24RenderResult> fetchLessonsInRange({
    required String scope,
    required String host,
    required String unitGuid,
    required String schoolYearGuid,
    required Skola24SelectionType selectionType,
    required String selection,
    required DateTime from,
    required DateTime to,
  });
}

/// A schedule client that owns resources and can release them.
abstract interface class CloseableSkola24ScheduleClient
    extends Skola24ScheduleClient {
  /// Releases resources owned by this client.
  void close();
}

/// Talks to the Skola24 timetable viewer API.
///
/// Every call needs the session scope, which [fetchScope] reads from the
/// widget page. All requests are JSON posts.
final class Skola24Client implements CloseableSkola24ScheduleClient {
  Skola24Client({String? baseUrl, http.Client? client})
    : _baseUrl = baseUrl ?? 'https://web.skola24.se',
      _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;

  /// The direct client reads the school configuration from the Skola24 API.
  @override
  bool get resolvesSchoolConfiguration => false;

  /// Reads the API scope from the widget page of one school.
  @override
  Future<String> fetchScope(
    String host,
    String schoolName, {
    String? widgetPath = 'timetable/timetable-viewer',
  }) async {
    final url = '$_baseUrl/$widgetPath/$host/$schoolName/';
    final response = await _client.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw Skola24Exception(
        'Could not read the Skola24 widget page (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    final scope = parseSkola24Scope(utf8.decode(response.bodyBytes));
    if (scope == null) {
      throw const Skola24Exception(
        'The Skola24 widget page did not contain a scope.',
      );
    }
    return scope;
  }

  /// The school units that can be rendered.
  ///
  /// The response nests the list under
  /// `getTimetableViewerUnitsResponse.units`.
  @override
  Future<List<Skola24School>> fetchUnits(
    String scope,
    String host,
  ) async {
    final data = await _post(
      'api/services/skola24/get/timetable/viewer/units',
      scope,
      <String, Object?>{
        'getTimetableViewerUnitsRequest': <String, Object?>{'hostName': host},
      },
    );
    final response = data['getTimetableViewerUnitsResponse'];
    if (response is! Map) return const [];
    final units = response['units'];
    if (units is! List) return const [];
    return units
        .map(Skola24School.fromJson)
        .whereType<Skola24School>()
        .toList(growable: false);
  }

  /// The school years that can be rendered.
  @override
  Future<List<Skola24SchoolYear>> fetchSchoolYears(
    String scope,
    String host,
  ) async {
    final data = await _post(
      'api/get/active/school/years',
      scope,
      <String, Object?>{'hostName': host, 'checkSchoolYearsFeatures': false},
    );
    final years = data['activeSchoolYears'];
    if (years is! List) return const [];
    return years
        .map(Skola24SchoolYear.fromJson)
        .whereType<Skola24SchoolYear>()
        .toList(growable: false);
  }

  /// Every class offered by one school.
  @override
  Future<List<Skola24Class>> fetchClasses(
    String scope,
    String host,
    String unitGuid,
  ) async {
    final data = await _post(
      'api/get/timetable/selection',
      scope,
      <String, Object?>{
        'hostName': host,
        'unitGuid': unitGuid,
        'filters': <String, Object?>{
          'class': true,
          'course': false,
          'group': false,
          'period': false,
          'room': false,
          'resource': false,
          'student': false,
          'subject': false,
          'teacher': false,
        },
      },
    );
    final classes = data['classes'];
    if (classes is! List) return const [];
    return classes
        .map(Skola24Class.fromJson)
        .whereType<Skola24Class>()
        .toList(growable: false);
  }

  /// A fresh render key. Keys are short-lived, so request one immediately
  /// before [fetchLessons].
  Future<String> fetchRenderKey(String scope, String host) async {
    final data = await _post('api/get/timetable/render/key', scope, null);
    final key = data['key'];
    if (key is! String || key.isEmpty) {
      throw const Skola24Exception('Skola24 did not return a render key.');
    }
    return key;
  }

  /// Encrypts a personal ID into the signature the render call expects.
  @override
  Future<String> fetchPersonSignature(String scope, String id) async {
    final data = await _post('api/encrypt/signature', scope, <String, Object?>{
      'signature': id,
    });
    final signature = data['signature'];
    if (signature is! String || signature.isEmpty) {
      throw const Skola24Exception('Skola24 did not return a signature.');
    }
    return signature;
  }

  /// Renders one week of a class or person schedule.
  ///
  /// The returned lessons carry absolute dates: the weekday of the entry is
  /// combined with the Monday of [week] in [year].
  Future<Skola24RenderResult> fetchLessons({
    required String scope,
    required String host,
    required String unitGuid,
    required String schoolYearGuid,
    required Skola24SelectionType selectionType,
    required String selection,
    required int week,
    required int year,
    String? renderKey,
  }) async {
    final key = renderKey ?? await fetchRenderKey(scope, host);
    final data = await _post('api/render/timetable', scope, <String, Object?>{
      'renderKey': key,
      'host': host,
      'unitGuid': unitGuid,
      'schoolYear': schoolYearGuid,
      'startDate': null,
      'endDate': null,
      'scheduleDay': 0,
      'blackAndWhite': false,
      'width': 1000,
      'height': 800,
      'selectionType': selectionType.apiValue,
      'selection': selection,
      'showHeader': false,
      'periodText': '',
      'week': week,
      'year': year,
      'privateFreeTextMode': null,
      'privateSelectionMode': false,
      'customerKey': '',
      'personalTimetable': false,
    });

    final weekStart = isoWeekStart(year, week);
    final lessonInfo = data['lessonInfo'];
    final colors = Skola24RenderColors.fromJson(data['boxList']);
    final lessons = <Skola24Lesson>[];
    if (lessonInfo is List) {
      for (final value in lessonInfo) {
        final lesson = Skola24Lesson.fromJson(
          value,
          weekStart: weekStart,
          colors: colors.byGuid,
        );
        if (lesson != null) lessons.add(lesson);
      }
    }
    final blockInfo = <String, String>{};
    final rawBlockInfo = data['blockInfo'];
    if (rawBlockInfo is List) {
      for (final value in rawBlockInfo) {
        if (value is Map) {
          final name = value['name'];
          final text = value['text'];
          if (name is String && text is String) blockInfo[name] = text;
        }
      }
    }
    DateTime? lastPublished;
    final metadata = data['metadata'];
    if (metadata is List && metadata.isNotEmpty) {
      final first = metadata.first;
      if (first is Map && first['lastPublished'] is String) {
        lastPublished = DateTime.tryParse(first['lastPublished'] as String);
      }
    }
    final messages = <String>[];
    final validation = data['validation'];
    if (validation is List) {
      for (final value in validation) {
        if (value is String && value.isNotEmpty) messages.add(value);
      }
    }
    return Skola24RenderResult(
      lessons: lessons,
      blockInfo: blockInfo,
      lastPublished: lastPublished,
      validationMessages: messages,
    );
  }

  /// Renders every week that overlaps [from] and [to].
  ///
  /// The upstream API renders one week at a time, so a range is fetched week
  /// by week. A render key is fetched for every week because the keys are
  /// short-lived and single-use.
  @override
  Future<Skola24RenderResult> fetchLessonsInRange({
    required String scope,
    required String host,
    required String unitGuid,
    required String schoolYearGuid,
    required Skola24SelectionType selectionType,
    required String selection,
    required DateTime from,
    required DateTime to,
  }) async {
    if (to.isBefore(from)) {
      throw ArgumentError.value(
        to,
        'to',
        'Must not be before the start of the range.',
      );
    }

    final lessons = <Skola24Lesson>[];
    final blockInfo = <String, String>{};
    final messages = <String>[];
    DateTime? lastPublished;

    var cursor = DateTime(from.year, from.month, from.day);
    final last = DateTime(to.year, to.month, to.day);

    while (!cursor.isAfter(last)) {
      final result = await fetchLessons(
        scope: scope,
        host: host,
        unitGuid: unitGuid,
        schoolYearGuid: schoolYearGuid,
        selectionType: selectionType,
        selection: selection,
        week: isoWeekNumber(cursor),
        year: isoWeekYear(cursor),
      );
      lessons.addAll(result.lessons);
      blockInfo.addAll(result.blockInfo);
      messages.addAll(result.validationMessages);
      final published = result.lastPublished;
      if (published != null &&
          (lastPublished == null || published.isAfter(lastPublished))) {
        lastPublished = published;
      }
      // Move to the Monday of the next week.
      cursor = cursor.add(Duration(days: 7 - (cursor.weekday - 1)));
    }

    return Skola24RenderResult(
      lessons: lessons,
      blockInfo: blockInfo,
      lastPublished: lastPublished,
      validationMessages: messages,
    );
  }

  Future<Map<String, Object?>> _post(
    String path,
    String scope,
    Object? body,
  ) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl/$path'),
      headers: <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
        'X-Requested-With': 'XMLHttpRequest',
        'X-Scope': scope,
      },
      body: body == null ? 'null' : jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw Skola24Exception(
        'Skola24 call $path failed (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw Skola24Exception('Skola24 call $path did not return JSON.');
    }
    if (decoded is! Map) {
      throw Skola24Exception('Skola24 call $path returned no object.');
    }
    final data = decoded['data'];
    if (data is! Map) {
      final error = decoded['error'] ?? decoded['exception'];
      throw Skola24Exception(
        error is String && error.isNotEmpty
            ? error
            : 'Skola24 call $path returned no data.',
      );
    }
    final messages = <String>[];
    final validation = decoded['validation'];
    if (validation is List) {
      for (final value in validation) {
        final message = value['message'];
        if (message is String && message.isNotEmpty) messages.add(message);
      }
    }
    final error = decoded['error'] ?? decoded['exception'];
    if (error is String && error.isNotEmpty) messages.add(error);
    final dataObject = data.cast<String, Object?>();
    if (messages.isNotEmpty) dataObject['validation'] = messages;
    return dataObject;
  }

  void close() => _client.close();
}