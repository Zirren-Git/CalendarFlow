import 'dart:convert';

import 'package:flow_gtc/flow_gtc.dart';
import 'package:flow_gtc_proxy/flow_gtc_proxy.dart';
import 'package:flow_skola24/flow_skola24.dart';
import 'package:test/test.dart';

void main() {
  group('Skola24 proxy routes', () {
    test('returns the class list in the documented envelope', () async {
      final upstream = FakeSkola24Upstream(
        classes: const [
          Skola24Class(groupGuid: 'guid-t1cs', groupName: 'T1cs'),
          Skola24Class(groupGuid: 'guid-s1', groupName: 'S1'),
        ],
      );
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/api/skola24/classes'));

      expect(response.statusCode, 200);
      expect(response.headers['Content-Type'], contains('application/json'));
      expect(upstream.classCalls, 1);
      expect(_json(response), {
        'classes': [
          {'groupGuid': 'guid-t1cs', 'groupName': 'T1cs'},
          {'groupGuid': 'guid-s1', 'groupName': 'S1'},
        ],
      });
    });

    test('returns a class schedule for the requested week', () async {
      final upstream = FakeSkola24Upstream(
        lessons: [
          Skola24Lesson(
            guidId: 'lesson-1',
            texts: const ['Programmering 1', 'SJK', 'T13'],
            start: DateTime(2026, 11, 23, 8, 10),
            end: DateTime(2026, 11, 23, 11, 30),
            dayOfWeekNumber: 1,
            color: '#A875DB',
          ),
        ],
      );
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/skola24/schedules/guid-t1cs?week=48&year=2026'),
      );

      expect(response.statusCode, 200);
      expect(upstream.lastSelectionType, Skola24SelectionType.classGuid);
      expect(upstream.lastSelection, 'guid-t1cs');
      expect(upstream.lastWeek, 48);
      expect(upstream.lastYear, 2026);

      final body = _json(response);
      final lessons = body['lessons']! as List<Object?>;
      expect(lessons, hasLength(1));
      expect((lessons.single! as Map<String, Object?>)['guidId'], 'lesson-1');
      expect((lessons.single! as Map<String, Object?>)['name'], 'Programmering 1');
      // The colour of the subject is forwarded so the browser can paint a
      // lesson exactly like the direct client does.
      expect((lessons.single! as Map<String, Object?>)['color'], '#A875DB');
    });

    test('omits the colour when the upstream reports none', () async {
      final upstream = FakeSkola24Upstream(
        lessons: [
          Skola24Lesson(
            guidId: 'lesson-2',
            texts: const ['Programmering 2', 'SJK', 'T13'],
            start: DateTime(2026, 11, 24, 8, 10),
            end: DateTime(2026, 11, 24, 11, 30),
            dayOfWeekNumber: 2,
          ),
        ],
      );
      final response = await _handler(upstream).handle(
        _request('/api/skola24/schedules/guid-t1cs?week=48&year=2026'),
      );

      final lessons = _json(response)['lessons']! as List<Object?>;
      expect(lessons.single! as Map<String, Object?>, isNot(contains('color')));
    });

    test('returns a personal schedule for the requested week', () async {
      final upstream = FakeSkola24Upstream();
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/skola24/persons/T1cs?week=48&year=2026'),
      );

      expect(response.statusCode, 200);
      expect(upstream.lastSelectionType, Skola24SelectionType.person);
      expect(upstream.lastSelection, 'T1cs');
    });

    test('rejects a request without a valid week and year', () async {
      final upstream = FakeSkola24Upstream();
      final handler = _handler(upstream);

      final missing = await handler.handle(
        _request('/api/skola24/schedules/guid-t1cs'),
      );
      expect(missing.statusCode, 400);
      expect(_errorCode(missing), 'invalid_week');

      final outOfRange = await handler.handle(
        _request('/api/skola24/schedules/guid-t1cs?week=99&year=2026'),
      );
      expect(outOfRange.statusCode, 400);
      expect(_errorCode(outOfRange), 'invalid_week');
    });

    test('caches a schedule per week and selection', () async {
      final upstream = FakeSkola24Upstream();
      final handler = _handler(upstream);

      await handler.handle(
        _request('/api/skola24/schedules/guid-t1cs?week=48&year=2026'),
      );
      final second = await handler.handle(
        _request('/api/skola24/schedules/guid-t1cs?week=48&year=2026'),
      );

      expect(second.headers['X-Cache'], 'HIT');
      expect(upstream.scheduleCalls, 1);

      await handler.handle(
        _request('/api/skola24/schedules/guid-t1cs?week=49&year=2026'),
      );
      expect(upstream.scheduleCalls, 2);
    });

    test('reports an upstream validation message as a bad gateway', () async {
      final upstream = FakeSkola24Upstream(
        error: const Skola24Exception('Felaktigt ID'),
      );
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/skola24/persons/NOPE?week=48&year=2026'),
      );

      expect(response.statusCode, 502);
      expect(_errorCode(response), 'upstream_error');
    });

    test('reports a timeout as a service unavailable', () async {
      final upstream = FakeSkola24Upstream(
        error: const Skola24Exception('The request timed out.'),
      );
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/skola24/classes'),
      );

      expect(response.statusCode, 503);
      expect(_errorCode(response), 'upstream_timeout');
    });

    test('answers a CORS preflight for the Skola24 routes', () async {
      final upstream = FakeSkola24Upstream();
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/skola24/classes', method: 'OPTIONS'),
      );

      expect(response.statusCode, 204);
      expect(response.headers['Access-Control-Allow-Methods'], contains('GET'));
    });

    test('returns not found when the proxy serves no Skola24 upstream', () async {
      final handler = GtcProxyHandler(
        upstream: FakeGtcUpstream(),
        config: const ProxyConfig(),
      );

      final response = await handler.handle(_request('/api/skola24/classes'));

      expect(response.statusCode, 404);
      expect(_errorCode(response), 'not_found');
    });
  });
}

GtcProxyHandler _handler(
  Skola24Upstream upstream, {
  ProxyConfig config = const ProxyConfig(),
}) {
  return GtcProxyHandler(
    upstream: FakeGtcUpstream(),
    config: config,
    skola24Upstream: upstream,
  );
}

ProxyRequest _request(
  String path, {
  String method = 'GET',
  Map<String, String> headers = const {},
  String remoteAddress = '192.0.2.10',
}) {
  return ProxyRequest(
    method: method,
    uri: Uri.parse(path),
    headers: {
      for (final entry in headers.entries) entry.key.toLowerCase(): entry.value,
    },
    remoteAddress: remoteAddress,
    host: 'proxy.local',
  );
}

Map<String, Object?> _json(ProxyResponse response) {
  return jsonDecode(response.body) as Map<String, Object?>;
}

String _errorCode(ProxyResponse response) {
  final body = _json(response);
  final error = body['error'] as Map<String, Object?>;
  return error['code'] as String;
}

final class FakeSkola24Upstream implements Skola24Upstream {
  final List<Skola24Class> classes;
  final List<Skola24Lesson> lessons;
  Object? error;

  int classCalls = 0;
  int scheduleCalls = 0;
  Skola24SelectionType? lastSelectionType;
  String? lastSelection;
  int? lastWeek;
  int? lastYear;

  FakeSkola24Upstream({
    this.classes = const [],
    this.lessons = const [],
    this.error,
  });

  @override
  Future<List<Skola24School>> fetchUnits() async => const [
    Skola24School(
      unitGuid: 'unit-guid',
      unitId: 'Göteborgs Tekniska College',
    ),
  ];

  @override
  Future<List<Skola24Class>> fetchClasses() async {
    classCalls += 1;
    if (error case final failure?) throw failure;
    return classes;
  }

  @override
  Future<Skola24RenderResult> fetchLessons({
    required Skola24SelectionType selectionType,
    required String selection,
    required int week,
    required int year,
  }) async {
    scheduleCalls += 1;
    lastSelectionType = selectionType;
    lastSelection = selection;
    lastWeek = week;
    lastYear = year;
    if (error case final failure?) throw failure;
    return Skola24RenderResult(lessons: lessons);
  }
}

final class FakeGtcUpstream implements GtcUpstream {
  @override
  Future<List<GtcClass>> fetchClasses() async => const [];

  @override
  Future<GtcSchedule> fetchSchedule(String classCode) async =>
      GtcSchedule(classCode: classCode, items: const []);
}
