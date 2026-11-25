import 'package:flow_gtc/flow_gtc.dart';
import 'package:http/http.dart' as http;

/// The small part of the GTC client used by the proxy.
abstract interface class GtcUpstream {
  Future<List<GtcClass>> fetchClasses();

  Future<GtcSchedule> fetchSchedule(String classCode);
}

/// Adapts the shared flow_gtc package to the proxy's upstream interface.
final class PackageGtcUpstream implements GtcUpstream {
  final String? baseUrl;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;
  final DateTime Function() _now;

  PackageGtcUpstream({
    this.baseUrl,
    this.timeout = const Duration(seconds: 20),
    http.Client? client,
    DateTime Function()? now,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _now = now ?? DateTime.now;

  @override
  Future<List<GtcClass>> fetchClasses() async {
    final classes = await fetchGtcClasses(
      baseUrl: baseUrl,
      client: _client,
      timeout: timeout,
    );

    if (classes.isEmpty) {
      throw const FormatException('The GTC class list response was malformed.');
    }
    if (classes.any((item) => !isValidGtcClassCode(item.code))) {
      throw const FormatException(
        'The GTC class list response contained an invalid class code.',
      );
    }
    return classes;
  }

  @override
  Future<GtcSchedule> fetchSchedule(String classCode) async {
    if (!isValidGtcClassCode(classCode)) {
      throw ArgumentError.value(classCode, 'classCode', 'Invalid class code.');
    }

    final schedule = await fetchGtcSchedule(
      classCode: classCode,
      baseUrl: baseUrl,
      client: _client,
      timeout: timeout,
      now: _now,
    );

    if (!schedule.isValid) {
      throw const FormatException('The GTC schedule response was malformed.');
    }
    if (schedule.classCode != classCode) {
      throw const FormatException(
        'The GTC schedule response did not match the requested class.',
      );
    }
    return schedule;
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
