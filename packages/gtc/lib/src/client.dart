/// HTTP clients for fetching GTC data directly or through the JSON proxy.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'class_code.dart';
import 'exceptions.dart';
import 'models.dart';
import 'parser.dart';

/// Base URL of the legacy GTC provschema pages.
const String gtcBaseUrl = 'https://www.gtc.com/provschema';

/// Exact URL of the GTC class-list page.
const String gtcClassesUrl = '$gtcBaseUrl/provschema.asp';

/// Common contract for clients that can fetch GTC classes and schedules.
///
/// The interface intentionally exposes only the operations shared by the
/// direct and proxy clients. Call [GtcClient.fetchSchedule] directly when its
/// optional `referenceDate` year anchor is needed.
abstract interface class GtcScheduleClient {
  /// Fetches the classes advertised by GTC.
  Future<List<GtcClass>> fetchClasses();

  /// Fetches the schedule for [classCode].
  ///
  /// A structurally valid schedule, including one with no activities, is
  /// returned normally. A malformed upstream schedule throws
  /// [GtcParseException].
  Future<GtcSchedule> fetchSchedule(String classCode);
}

/// A schedule client that owns resources and can release them.
abstract interface class CloseableGtcScheduleClient extends GtcScheduleClient {
  /// Releases resources owned by this client.
  void close();
}

/// Builds the canonical URL for a GTC class schedule.
Uri gtcScheduleUrl(String classCode) {
  _validateClassCode(classCode);
  return Uri.https('www.gtc.com', '/provschema/kalender.asp', <String, String>{
    'klass': classCode,
  });
}

/// Client for the legacy GTC HTML service.
///
/// The client owns its [http.Client] unless one is injected. Call [close] when
/// the instance is no longer needed.
final class GtcClient implements CloseableGtcScheduleClient {
  /// Creates a direct GTC client.
  GtcClient({
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
    DateTime Function()? now,
  }) : baseUrl = _validatedBaseUrl(baseUrl ?? gtcBaseUrl),
       _client = client ?? http.Client(),
       _ownsClient = client == null,
       _now = now ?? DateTime.now;

  /// Base URL of the GTC provschema directory.
  final String baseUrl;

  /// Maximum duration of one upstream request.
  final Duration timeout;

  final http.Client _client;
  final bool _ownsClient;
  final DateTime Function() _now;

  /// Fetches the classes advertised by GTC.
  Future<List<GtcClass>> fetchClasses() async {
    final uri = _pageUri('provschema.asp');
    final body = await _getLatin1Text(uri);
    return parseGtcClassList(body);
  }

  /// Alias matching the top-level function name.
  Future<List<GtcClass>> fetchGtcClasses() => fetchClasses();

  /// Alias matching the top-level function name.
  Future<GtcSchedule> fetchGtcSchedule(
    String classCode, {
    DateTime? referenceDate,
  }) => fetchSchedule(classCode, referenceDate: referenceDate);

  /// Fetches and parses the schedule for [classCode].
  ///
  /// [referenceDate] supplies a year anchor for schedules whose activities do
  /// not include registration timestamps. When omitted, the current date is
  /// used as a best-effort anchor. Malformed upstream HTML throws
  /// [GtcParseException].
  Future<GtcSchedule> fetchSchedule(
    String classCode, {
    DateTime? referenceDate,
  }) async {
    _validateClassCode(classCode);
    final uri = _pageUri(
      'kalender.asp',
      queryParameters: <String, String>{'klass': classCode},
    );
    final body = await _getLatin1Text(uri);
    return parseGtcScheduleOrThrow(
      body,
      classCode,
      referenceDate: referenceDate ?? _now(),
    );
  }

  /// Releases the underlying HTTP client when it is owned by this instance.
  void close() {
    if (_ownsClient) _client.close();
  }

  Uri _pageUri(String page, {Map<String, String>? queryParameters}) {
    final uri = Uri.parse(baseUrl);
    final pathSegments = <String>[
      ...uri.pathSegments.where((segment) => segment.isNotEmpty),
      page,
    ];
    return _uriWithPathSegments(
      uri,
      pathSegments,
      queryParameters: queryParameters,
    );
  }

  Future<String> _getLatin1Text(Uri uri) async {
    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        throw GtcHttpException(
          'GTC returned HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
          uri: uri,
        );
      }
      // The legacy service explicitly serves ISO-8859-1, independently of any
      // charset header that may be omitted or incorrect.
      return const Latin1Codec().decode(response.bodyBytes);
    } on TimeoutException catch (error) {
      throw GtcTimeoutException(
        'The GTC request timed out.',
        uri: uri,
        cause: error,
      );
    } on GtcException {
      rethrow;
    } on http.ClientException catch (error) {
      throw GtcException(
        'The GTC request could not be completed.',
        uri: uri,
        cause: error,
      );
    }
  }
}

/// Alternative name for [GtcClient].
///
/// This alias keeps the direct/proxy distinction explicit at call sites.
typedef DirectGtcClient = GtcClient;

/// Client for the Flow GTC JSON proxy.
///
/// The proxy exposes `GET /api/gtc/classes` and
/// `GET /api/gtc/schedules/{classCode}`.
final class ProxyGtcClient implements CloseableGtcScheduleClient {
  /// Creates a proxy client whose [baseUrl] is the deployment origin.
  ///
  /// The client appends the canonical `api/gtc` route to this base. Use
  /// [ProxyGtcClient.forApiBase] when the supplied URL already ends in
  /// `/api/gtc`.
  ProxyGtcClient({
    String baseUrl = 'http://localhost:8080',
    Uri? baseUri,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : baseUri = _validatedBaseUri(baseUri ?? Uri.parse(baseUrl)),
       _usesApiBase = false,
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  /// Creates a proxy client for an exact API base such as `/api/gtc`.
  ProxyGtcClient.forApiBase({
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

  /// Fetches classes from `/api/gtc/classes`.
  Future<List<GtcClass>> fetchClasses() async {
    final uri = _proxyUri(const <String>['classes']);
    final json = await _getJson(uri);
    final Object? classesJson = switch (json) {
      Map<String, dynamic>() => json['classes'],
      List<dynamic>() => json,
      _ => null,
    };
    if (classesJson is! List) {
      throw GtcParseException(
        'The GTC proxy returned an invalid class-list response.',
        uri: uri,
      );
    }

    final classes = <GtcClass>[];
    for (final value in classesJson) {
      if (value is! Map) {
        throw GtcParseException(
          'The GTC proxy returned an invalid class-list response.',
          uri: uri,
        );
      }
      try {
        classes.add(GtcClass.fromJson(Map<String, dynamic>.from(value)));
      } on FormatException catch (error) {
        throw GtcParseException(
          'The GTC proxy returned an invalid class-list response.',
          uri: uri,
          cause: error,
        );
      }
    }
    return List<GtcClass>.unmodifiable(classes);
  }

  /// Fetches a schedule from `/api/gtc/schedules/{classCode}`.
  Future<GtcSchedule> fetchSchedule(String classCode) async {
    _validateClassCode(classCode);
    final uri = _proxyUri(<String>['schedules', classCode]);
    final json = await _getJson(uri, classCode: classCode);
    if (json is! Map) {
      throw GtcParseException(
        'The GTC proxy returned an invalid schedule response.',
        classCode: classCode,
        uri: uri,
      );
    }
    try {
      final schedule = GtcSchedule.fromJson(Map<String, dynamic>.from(json));
      if (schedule.classCode != classCode) {
        throw GtcParseException(
          'The GTC proxy returned a schedule for a different class.',
          classCode: classCode,
          uri: uri,
          validationError:
              'Expected class code "$classCode", received "${schedule.classCode}".',
        );
      }
      if (!schedule.isValid) {
        throw GtcParseException(
          'The GTC proxy returned an invalid schedule.',
          classCode: classCode,
          uri: uri,
          validationError: schedule.validationError,
        );
      }
      return schedule;
    } on GtcException {
      rethrow;
    } on FormatException catch (error) {
      throw GtcParseException(
        'The GTC proxy returned an invalid schedule response.',
        classCode: classCode,
        uri: uri,
        cause: error,
      );
    }
  }

  /// Alias matching the direct client's method name.
  Future<List<GtcClass>> fetchGtcClasses() => fetchClasses();

  /// Alias matching the direct client's method name.
  Future<GtcSchedule> fetchGtcSchedule(String classCode) =>
      fetchSchedule(classCode);

  /// Releases the underlying HTTP client when it is owned by this instance.
  void close() {
    if (_ownsClient) _client.close();
  }

  Uri _proxyUri(List<String> pathSegments) {
    final basePathSegments = baseUri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    final routeSegments = _usesApiBase
        ? const <String>[]
        : const <String>['api', 'gtc'];
    return _uriWithPathSegments(baseUri, <String>[
      ...basePathSegments,
      ...routeSegments,
      ...pathSegments,
    ]);
  }

  Future<Object?> _getJson(Uri uri, {String? classCode}) async {
    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        final error = _proxyErrorEnvelope(response);
        throw GtcHttpException(
          error?.message ??
              'The GTC proxy returned HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
          classCode: classCode,
          uri: uri,
          errorCode: error?.code,
        );
      }

      final Object? decoded;
      try {
        decoded = jsonDecode(_decodeJsonText(response));
      } on FormatException catch (error) {
        throw GtcParseException(
          'The GTC proxy returned invalid JSON.',
          classCode: classCode,
          uri: uri,
          cause: error,
        );
      }
      return decoded;
    } on TimeoutException catch (error) {
      throw GtcTimeoutException(
        'The GTC proxy request timed out.',
        classCode: classCode,
        uri: uri,
        cause: error,
      );
    } on GtcException {
      rethrow;
    } on http.ClientException catch (error) {
      throw GtcException(
        'The GTC proxy request could not be completed.',
        classCode: classCode,
        uri: uri,
        cause: error,
      );
    }
  }
}

/// Fetches the list of available classes directly from GTC.
Future<List<GtcClass>> fetchGtcClasses({
  String? baseUrl,
  http.Client? client,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final direct = GtcClient(baseUrl: baseUrl, client: client, timeout: timeout);
  try {
    return await direct.fetchClasses();
  } finally {
    direct.close();
  }
}

/// Fetches and parses the schedule for a class directly from GTC.
Future<GtcSchedule> fetchGtcSchedule({
  required String classCode,
  String? baseUrl,
  http.Client? client,
  Duration timeout = const Duration(seconds: 20),
  DateTime? referenceDate,
  DateTime Function()? now,
}) async {
  final direct = GtcClient(
    baseUrl: baseUrl,
    client: client,
    timeout: timeout,
    now: now,
  );
  try {
    return await direct.fetchSchedule(classCode, referenceDate: referenceDate);
  } finally {
    direct.close();
  }
}

Uri _uriWithPathSegments(
  Uri base,
  List<String> pathSegments, {
  Map<String, String>? queryParameters,
}) => Uri(
  scheme: base.scheme,
  userInfo: base.userInfo,
  host: base.host,
  port: base.hasPort ? base.port : null,
  pathSegments: pathSegments,
  queryParameters: queryParameters,
);

String _normalizeBaseUrl(String value) {
  var normalized = value.trim();
  while (normalized.endsWith('/')) {
    normalized = normalized.substring(0, normalized.length - 1);
  }
  return normalized;
}

String _validatedBaseUrl(String value) {
  final normalized = _normalizeBaseUrl(value);
  final uri = Uri.tryParse(normalized);
  if (uri == null ||
      !uri.isAbsolute ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw ArgumentError.value(
      value,
      'baseUrl',
      'Must be an absolute HTTP(S) URL without credentials, a query, or a fragment.',
    );
  }
  return normalized;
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
      segments.last != 'gtc') {
    throw ArgumentError.value(
      value.toString(),
      'baseUrl',
      'Must be an absolute HTTP(S) API base ending in /api/gtc.',
    );
  }
  return uri;
}

void _validateClassCode(String classCode) {
  if (!isValidGtcClassCode(classCode)) {
    throw ArgumentError.value(
      classCode,
      'classCode',
      'Must contain only Unicode letters or numbers and be at most '
          '$maxGtcClassCodeLength Unicode code points.',
    );
  }
}

({String code, String message})? _proxyErrorEnvelope(http.Response response) {
  try {
    final decoded = jsonDecode(_decodeJsonText(response));
    if (decoded is! Map) return null;
    final error = decoded['error'];
    if (error is! Map) return null;
    final code = error['code'];
    final message = error['message'];
    if (code is! String ||
        code.isEmpty ||
        message is! String ||
        message.isEmpty) {
      return null;
    }
    return (code: code, message: message);
  } on FormatException {
    return null;
  }
}

String _decodeJsonText(http.Response response) {
  final contentType = response.headers['content-type']?.toLowerCase() ?? '';
  if (contentType.contains('charset=utf-8') ||
      contentType.contains('charset=utf8')) {
    return utf8.decode(response.bodyBytes);
  }
  if (contentType.contains('charset=iso-8859-1') ||
      contentType.contains('charset=latin1')) {
    return const Latin1Codec().decode(response.bodyBytes);
  }

  // JSON is UTF-8 by default. Some lightweight test or legacy servers omit
  // the charset parameter, so fall back to Latin-1 only when UTF-8 is invalid.
  try {
    return utf8.decode(response.bodyBytes);
  } on FormatException {
    return const Latin1Codec().decode(response.bodyBytes);
  }
}
