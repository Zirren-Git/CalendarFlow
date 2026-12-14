/// Client for the Flow Skola24 JSON proxy.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'client.dart';
import 'lesson.dart';
import 'school.dart';
import 'week.dart';

/// Client for the Flow Skola24 JSON proxy.
///
/// The proxy exposes `GET /api/skola24/classes`,
/// `GET /api/skola24/schedules/{groupGuid}`, and
/// `GET /api/skola24/persons/{id}`.
final class ProxySkola24Client implements CloseableSkola24ScheduleClient {
  /// Creates a proxy client whose [baseUrl] is the deployment origin.
  ///
  /// The client appends the canonical `api/skola24` route to this base. Use
  /// [ProxySkola24Client.forApiBase] when the supplied URL already ends in
  /// `/api/skola24`.
  ProxySkola24Client({
    String baseUrl = 'http://localhost:8080',
    Uri? baseUri,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : baseUri = _validatedBaseUri(baseUri ?? Uri.parse(baseUrl)),
       _usesApiBase = false,
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  /// Creates a proxy client for an exact API base such as `/api/skola24`.
  ProxySkola24Client.forApiBase({
    required String baseUrl,
    Uri? baseUri,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : baseUri = _validatedApiBaseUri(baseUri ?? Uri.parse(baseUrl)),
       _usesApiBase = true,
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  /// Base URI of the proxy.
  final Uri baseUri;

  final bool _usesApiBase;

  /// Maximum duration of one proxy request.
  final Duration timeout;

  final http.Client _client;
  final bool _ownsClient;

  /// The proxy holds the school configuration, so the scope is not needed.
  @override
  bool get resolvesSchoolConfiguration => true;

  /// The proxy holds the school configuration, so the scope is not needed.
  @override
  Future<String> fetchScope(String host, String schoolName) async => '';

  /// The proxy serves one school, so the unit list is not exposed.
  @override
  Future<List<Skola24School>> fetchUnits(String scope, String host) async =>
      const [];

  /// The proxy serves one school, so the year list is not exposed.
  @override
  Future<List<Skola24SchoolYear>> fetchSchoolYears(
    String scope,
    String host,
  ) async => const [];

  /// Fetches the classes from `/api/skola24/classes`.
  @override
  Future<List<Skola24Class>> fetchClasses(
    String scope,
    String host,
    String unitGuid,
  ) async {
    final uri = _proxyUri(const <String>['classes']);
    final json = await _getJson(uri);
    final classesJson = json is Map ? json['classes'] : json;
    if (classesJson is! List) {
      throw Skola24Exception(
        'The Skola24 proxy returned an invalid class-list response.',
        statusCode: 200,
      );
    }

    final classes = <Skola24Class>[];
    for (final value in classesJson) {
      if (value is! Map) {
        throw Skola24Exception(
          'The Skola24 proxy returned an invalid class-list response.',
          statusCode: 200,
        );
      }
      final item = Skola24Class.fromJson(Map<String, dynamic>.from(value));
      if (item == null) {
        throw Skola24Exception(
          'The Skola24 proxy returned an invalid class-list response.',
          statusCode: 200,
        );
      }
      classes.add(item);
    }
    return List<Skola24Class>.unmodifiable(classes);
  }

  /// The proxy encrypts the personal ID itself, so no signature is needed.
  @override
  Future<String> fetchPersonSignature(String scope, String id) async => id;

  /// Fetches every week that overlaps [from] and [to].
  ///
  /// The proxy renders one week at a time, so a range is fetched week by
  /// week.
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
    final lessons = <Skola24Lesson>[];
    final messages = <String>[];
    DateTime? lastPublished;

    var weekStart = isoWeekMondayOf(from);
    final lastWeekStart = isoWeekMondayOf(to);
    while (!weekStart.isAfter(lastWeekStart)) {
      final result = await _fetchWeek(
        selectionType: selectionType,
        selection: selection,
        weekStart: weekStart,
      );
      lessons.addAll(result.lessons);
      messages.addAll(result.validationMessages);
      final published = result.lastPublished;
      if (published != null &&
          (lastPublished == null || published.isAfter(lastPublished))) {
        lastPublished = published;
      }
      weekStart = weekStart.add(const Duration(days: 7));
    }

    return Skola24RenderResult(
      lessons: List<Skola24Lesson>.unmodifiable(lessons),
      lastPublished: lastPublished,
      validationMessages: List<String>.unmodifiable(messages),
    );
  }

  /// Releases the underlying HTTP client when it is owned by this instance.
  @override
  void close() {
    if (_ownsClient) _client.close();
  }

  Future<Skola24RenderResult> _fetchWeek({
    required Skola24SelectionType selectionType,
    required String selection,
    required DateTime weekStart,
  }) async {
    final route = selectionType == Skola24SelectionType.person
        ? 'persons'
        : 'schedules';
    final uri = _proxyUri(
      <String>[route, selection],
      queryParameters: <String, String>{
        'week': '${isoWeekNumber(weekStart)}',
        'year': '${isoWeekYear(weekStart)}',
      },
    );
    final json = await _getJson(uri);
    if (json is! Map) {
      throw Skola24Exception(
        'The Skola24 proxy returned an invalid schedule response.',
        statusCode: 200,
      );
    }

    final lessonsJson = json['lessons'];
    if (lessonsJson is! List) {
      throw Skola24Exception(
        'The Skola24 proxy returned an invalid schedule response.',
        statusCode: 200,
      );
    }

    final lessons = <Skola24Lesson>[];
    for (final value in lessonsJson) {
      if (value is! Map) {
        throw Skola24Exception(
          'The Skola24 proxy returned an invalid schedule response.',
          statusCode: 200,
        );
      }
      final lesson = _lessonFromProxyJson(
        Map<String, dynamic>.from(value),
        weekStart: weekStart,
      );
      if (lesson != null) lessons.add(lesson);
    }

    final messages = <String>[];
    final rawMessages = json['validationMessages'];
    if (rawMessages is List) {
      for (final value in rawMessages) {
        if (value is String && value.isNotEmpty) messages.add(value);
      }
    }

    final rawPublished = json['lastPublished'];
    final lastPublished = rawPublished is String
        ? DateTime.tryParse(rawPublished)
        : null;

    return Skola24RenderResult(
      lessons: lessons,
      lastPublished: lastPublished,
      validationMessages: messages,
    );
  }

  /// Reads one lesson of a proxy response.
  ///
  /// The proxy sends absolute ISO timestamps, so the weekday is derived from
  /// the start instead of trusting an upstream weekday number.
  static Skola24Lesson? _lessonFromProxyJson(
    Map<String, dynamic> json, {
    required DateTime weekStart,
  }) {
    final guid = json['guidId'];
    if (guid is! String || guid.isEmpty) return null;

    final start = DateTime.tryParse(json['start'] as String? ?? '');
    final end = DateTime.tryParse(json['end'] as String? ?? '');
    if (start == null || end == null) return null;

    final texts = <String>[];
    final rawTexts = json['texts'];
    if (rawTexts is List) {
      for (final value in rawTexts) {
        if (value is String) texts.add(value);
      }
    }

    final rawDay = json['dayOfWeekNumber'];
    final day = rawDay is int
        ? rawDay
        : start.difference(weekStart).inDays + 1;

    final blockName = json['blockName'];

    return Skola24Lesson(
      guidId: guid,
      texts: texts,
      start: start,
      end: end,
      dayOfWeekNumber: day < 1 || day > 7 ? 1 : day,
      blockName: blockName is String ? blockName : '',
      color: normalizeSkola24Color(json['color']),
    );
  }

  Uri _proxyUri(
    List<String> pathSegments, {
    Map<String, String>? queryParameters,
  }) {
    final basePathSegments = baseUri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    final routeSegments = _usesApiBase
        ? const <String>[]
        : const <String>['api', 'skola24'];
    return Uri(
      scheme: baseUri.scheme,
      userInfo: baseUri.userInfo,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      pathSegments: <String>[
        ...basePathSegments,
        ...routeSegments,
        ...pathSegments,
      ],
      queryParameters: queryParameters,
    );
  }

  Future<Object?> _getJson(Uri uri) async {
    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        throw Skola24Exception(
          _proxyErrorMessage(response) ??
              'The Skola24 proxy returned HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }

      try {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw Skola24Exception('The Skola24 proxy returned invalid JSON.');
      }
    } on TimeoutException {
      throw Skola24Exception('The Skola24 proxy request timed out.');
    } on Skola24Exception {
      rethrow;
    } on http.ClientException {
      throw Skola24Exception('The Skola24 proxy request could not be completed.');
    }
  }
}

String? _proxyErrorMessage(http.Response response) {
  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) return null;
    final error = decoded['error'];
    if (error is! Map) return null;
    final message = error['message'];
    if (message is! String || message.isEmpty) return null;
    return message;
  } on FormatException {
    return null;
  }
}

Uri _validatedBaseUri(Uri value) {
  if (!value.isAbsolute ||
      (value.scheme != 'http' && value.scheme != 'https') ||
      value.host.isEmpty ||
      value.userInfo.isNotEmpty ||
      value.hasQuery ||
      value.hasFragment) {
    throw ArgumentError.value(
      value.toString(),
      'baseUrl',
      'Must be an absolute HTTP(S) URL without credentials, a query, or a fragment.',
    );
  }
  return value;
}

Uri _validatedApiBaseUri(Uri value) {
  final uri = _validatedBaseUri(value);
  final segments = uri.pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  if (segments.length < 2 ||
      segments[segments.length - 2] != 'api' ||
      segments.last != 'skola24') {
    throw ArgumentError.value(
      value.toString(),
      'baseUrl',
      'Must be an absolute HTTP(S) API base ending in /api/skola24.',
    );
  }
  return uri;
}
