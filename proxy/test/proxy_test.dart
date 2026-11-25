import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flow_gtc/flow_gtc.dart';
import 'package:flow_gtc_proxy/flow_gtc_proxy.dart';
import 'package:test/test.dart';

void main() {
  group('GTC proxy routes', () {
    test('returns the class list in the documented envelope', () async {
      final upstream = FakeGtcUpstream(
        classes: const [
          GtcClass(code: 'A123', displayName: 'Kurs A'),
          GtcClass(code: 'B456', displayName: 'Kurs B'),
        ],
      );
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 200);
      expect(response.headers['Content-Type'], contains('application/json'));
      expect(response.headers['X-Cache'], 'MISS');
      expect(upstream.classCalls, 1);
      expect(_json(response), {
        'classes': [
          {'code': 'A123', 'displayName': 'Kurs A'},
          {'code': 'B456', 'displayName': 'Kurs B'},
        ],
      });
    });

    test('rejects invalid class codes returned by the upstream', () async {
      final upstream = FakeGtcUpstream(
        classes: const [GtcClass(code: '../A123', displayName: 'Invalid')],
      );
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 502);
      expect(_errorCode(response), 'invalid_upstream_response');
    });

    test('returns a schedule and echoes the validated class code', () async {
      final upstream = FakeGtcUpstream(
        schedules: {
          'A123': GtcSchedule(
            clazz: const GtcClass(code: 'A123', displayName: 'Kurs A'),
            items: [
              GtcScheduleItem(
                date: DateTime.utc(2026, 11, 24),
                activity: GtcActivity(
                  id: 'activity-1',
                  title: 'Prov',
                  type: GtcActivityType.exam,
                  combinedTypes: const [GtcActivityType.submission],
                  teacher: 'Ada',
                  registrationTimestamp: null,
                ),
              ),
            ],
          ),
        },
      );
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/gtc/schedules/A123'),
      );

      expect(response.statusCode, 200);
      expect(upstream.requestedClassCodes, ['A123']);
      expect(_json(response), {
        'classCode': 'A123',
        'items': [
          {
            'date': '2026-11-24T00:00:00.000Z',
            'activity': {
              'id': 'activity-1',
              'title': 'Prov',
              'type': 'exam',
              'typeLabel': 'Prov',
              'teacher': 'Ada',
              'registrationTimestamp': null,
              'categories': ['Prov', 'Inlämning'],
              'combinedTypes': ['Inlämning'],
            },
          },
        ],
      });
    });

    test('rejects a schedule returned for a different class', () async {
      final upstream = FakeGtcUpstream(
        schedules: {'A123': GtcSchedule(classCode: 'B456', items: const [])},
      );
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/gtc/schedules/A123'),
      );

      expect(response.statusCode, 502);
      expect(_errorCode(response), 'invalid_upstream_response');
    });

    test('rejects invalid class codes before calling upstream', () async {
      final upstream = FakeGtcUpstream();
      final handler = _handler(upstream);

      for (final classCode in [
        'bad-code',
        'A' * (maxGtcClassCodeLength + 1),
        'course.name',
        'A%2FB',
      ]) {
        final response = await handler.handle(
          _request('/api/gtc/schedules/$classCode'),
        );
        expect(response.statusCode, 400, reason: classCode);
        expect(_errorCode(response), 'invalid_class_code');
      }

      expect(upstream.scheduleCalls, 0);
    });

    test(
      'accepts class codes allowed by the canonical GTC validator',
      () async {
        final upstream = FakeGtcUpstream();
        final handler = _handler(upstream);

        final response = await handler.handle(
          _request('/api/gtc/schedules/ÅÄÖ'),
        );

        expect(response.statusCode, 200);
        expect(upstream.requestedClassCodes, ['ÅÄÖ']);
      },
    );

    test('returns JSON 404 responses for unknown routes', () async {
      final handler = _handler(FakeGtcUpstream());

      final response = await handler.handle(_request('/does-not-exist'));

      expect(response.statusCode, 404);
      expect(response.headers['Content-Type'], contains('application/json'));
      expect(_errorCode(response), 'not_found');
    });

    test('health is independent of upstream', () async {
      final upstream = FakeGtcUpstream(error: StateError('unavailable'));
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/health'));

      expect(response.statusCode, 200);
      expect(_json(response)['status'], 'ok');
      expect(upstream.classCalls, 0);
      expect(upstream.scheduleCalls, 0);
    });
  });

  group('upstream failures', () {
    test('maps an upstream 404 for a schedule to a JSON 404', () async {
      final upstream = FakeGtcUpstream(
        scheduleError: GtcException(
          'Not found',
          statusCode: 404,
          classCode: 'A123',
        ),
      );
      final handler = _handler(upstream);

      final response = await handler.handle(
        _request('/api/gtc/schedules/A123'),
      );

      expect(response.statusCode, 404);
      expect(_errorCode(response), 'class_not_found');
    });

    test('maps upstream server errors to a sanitized JSON 502', () async {
      final upstream = FakeGtcUpstream(
        error: GtcException(
          'upstream HTML: <script>secret</script>',
          statusCode: 500,
        ),
      );
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 502);
      expect(_errorCode(response), 'upstream_error');
      expect(response.body, isNot(contains('secret')));
      expect(response.body, isNot(contains('<script>')));
    });

    test('maps malformed upstream data to a sanitized JSON 502', () async {
      final upstream = FakeGtcUpstream(
        error: FormatException('<html>malformed secret</html>'),
      );
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 502);
      expect(_errorCode(response), 'invalid_upstream_response');
      expect(response.body, isNot(contains('malformed secret')));
      expect(response.body, isNot(contains('<html>')));
    });

    test('maps an upstream timeout to JSON 503', () async {
      final upstream = FakeGtcUpstream(
        error: GtcException('Timeout fetching class list'),
      );
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 503);
      expect(_errorCode(response), 'upstream_timeout');
    });

    test('detects malformed HTML through the shared package client', () async {
      final upstreamServer = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      upstreamServer.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        request.response.write('<html>not a class list</html>');
        await request.response.close();
      });

      final upstream = PackageGtcUpstream(
        baseUrl: 'http://127.0.0.1:${upstreamServer.port}',
      );
      addTearDown(() async {
        upstream.close();
        await upstreamServer.close(force: true);
      });
      final handler = _handler(upstream);

      final response = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 502);
      expect(_errorCode(response), 'invalid_upstream_response');
      expect(response.body, isNot(contains('not a class list')));
    });
  });

  group('cache', () {
    test('serves a fresh response from cache', () async {
      var now = DateTime.utc(2026, 11, 23, 12);
      final upstream = FakeGtcUpstream(
        classes: const [GtcClass(code: 'A123', displayName: 'Kurs A')],
      );
      final handler = _handler(upstream, now: () => now);

      final first = await handler.handle(_request('/api/gtc/classes'));
      now = now.add(const Duration(minutes: 2));
      final second = await handler.handle(_request('/api/gtc/classes'));

      expect(first.headers['X-Cache'], 'MISS');
      expect(second.headers['X-Cache'], 'HIT');
      expect(second.headers['X-Cache-Age'], '120');
      expect(second.headers['Age'], '120');
      expect(upstream.classCalls, 1);
    });

    test('coalesces concurrent loads for the same key', () async {
      final cache = TtlCache(
        ttl: const Duration(minutes: 5),
        staleTtl: const Duration(hours: 1),
        maxEntries: 10,
      );
      final release = Completer<void>();
      var calls = 0;

      Future<String> loader() async {
        calls += 1;
        await release.future;
        return '{"value":true}';
      }

      final first = cache.getOrLoad('classes', loader);
      final second = cache.getOrLoad('classes', loader);
      await Future<void>.delayed(Duration.zero);

      expect(calls, 1);
      release.complete();
      final firstResult = await first;
      final secondResult = await second;
      expect(firstResult.body, secondResult.body);
      expect(secondResult.status, CacheStatus.miss);
    });

    test('serves stale data when refreshing an expired entry fails', () async {
      var now = DateTime.utc(2026, 11, 23, 12);
      final upstream = FakeGtcUpstream(
        classes: const [GtcClass(code: 'A123', displayName: 'Kurs A')],
      );
      final handler = _handler(upstream, now: () => now);
      await handler.handle(_request('/api/gtc/classes'));

      now = now.add(const Duration(minutes: 6));
      upstream.error = GtcException('temporary failure', statusCode: 503);
      final response = await handler.handle(_request('/api/gtc/classes'));
      final suppressed = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 200);
      expect(response.headers['X-Cache'], 'STALE');
      expect(response.headers['Warning'], contains('110'));
      expect(
        response.headers['Cache-Control'],
        contains('stale-if-error=3240'),
      );
      expect(_json(response)['classes'], hasLength(1));
      expect(suppressed.statusCode, 200);
      expect(suppressed.headers['X-Cache'], 'STALE');
      expect(upstream.classCalls, 2);

      now = now.add(const Duration(seconds: 31));
      await handler.handle(_request('/api/gtc/classes'));
      expect(upstream.classCalls, 3);
    });

    test('does not serve data outside the stale window', () async {
      var now = DateTime.utc(2026, 11, 23, 12);
      final upstream = FakeGtcUpstream(
        classes: const [GtcClass(code: 'A123', displayName: 'Kurs A')],
      );
      final handler = _handler(upstream, now: () => now);
      await handler.handle(_request('/api/gtc/classes'));

      now = now.add(const Duration(hours: 2));
      upstream.error = GtcException('temporary failure', statusCode: 503);
      final response = await handler.handle(_request('/api/gtc/classes'));

      expect(response.statusCode, 502);
      expect(_errorCode(response), 'upstream_error');
    });
  });

  group('CORS', () {
    test('parses comma-separated origins from the environment', () {
      final config = ProxyConfig.fromEnvironment({
        'ALLOWED_ORIGINS': 'https://app.example.com, https://admin.example.com',
      });

      expect(config.allowedOrigins, [
        'https://app.example.com',
        'https://admin.example.com',
      ]);
    });

    test('allows configured origins and supports preflight', () async {
      final handler = _handler(
        FakeGtcUpstream(),
        config: const ProxyConfig(
          allowedOrigins: [
            'https://app.example.com',
            'https://admin.example.com',
          ],
        ),
      );

      final response = await handler.handle(
        _request(
          '/api/gtc/classes',
          headers: {'origin': 'https://app.example.com'},
        ),
      );
      final preflight = await handler.handle(
        _request(
          '/api/gtc/classes',
          method: 'OPTIONS',
          headers: {
            'origin': 'https://app.example.com',
            'access-control-request-method': 'GET',
          },
        ),
      );

      expect(
        response.headers['Access-Control-Allow-Origin'],
        'https://app.example.com',
      );
      expect(response.headers['Vary'], 'Origin');
      expect(preflight.statusCode, 204);
      expect(
        preflight.headers['Access-Control-Allow-Origin'],
        'https://app.example.com',
      );
      expect(
        preflight.headers['Access-Control-Allow-Methods'],
        contains('GET'),
      );
    });

    test(
      'does not add an allow-origin header for a disallowed origin',
      () async {
        final handler = _handler(
          FakeGtcUpstream(),
          config: const ProxyConfig(
            allowedOrigins: ['https://app.example.com'],
          ),
        );

        final response = await handler.handle(
          _request(
            '/api/gtc/classes',
            headers: {'origin': 'https://evil.example.com'},
          ),
        );

        expect(response.statusCode, 200);
        expect(
          response.headers.containsKey('Access-Control-Allow-Origin'),
          isFalse,
        );
        expect(response.headers['Vary'], 'Origin');
      },
    );

    test('defaults to same-origin only', () async {
      final handler = _handler(FakeGtcUpstream());

      final sameOrigin = await handler.handle(
        _request('/api/gtc/classes', headers: {'origin': 'http://proxy.local'}),
      );
      final crossOrigin = await handler.handle(
        _request(
          '/api/gtc/classes',
          headers: {'origin': 'https://app.example.com'},
        ),
      );

      expect(
        sameOrigin.headers['Access-Control-Allow-Origin'],
        'http://proxy.local',
      );
      expect(
        crossOrigin.headers.containsKey('Access-Control-Allow-Origin'),
        isFalse,
      );
    });
  });

  test('production upstream accepts Unicode class codes', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final serving = server.listen((request) async {
      final path = request.uri.path;
      final fixture = path == '/provschema/provschema.asp'
          ? '../packages/gtc/test/fixtures/classes.html'
          : '../packages/gtc/test/fixtures/schedule.html';
      request.response.headers.contentType = ContentType(
        'text',
        'html',
        charset: 'iso-8859-1',
      );
      request.response.add(latin1.encode(await File(fixture).readAsString()));
      await request.response.close();
    });
    final upstream = PackageGtcUpstream(
      baseUrl: 'http://127.0.0.1:${server.port}/provschema',
    );
    addTearDown(() async {
      upstream.close();
      await server.close(force: true);
      await serving.cancel();
    });

    final classes = await upstream.fetchClasses();
    final schedule = await upstream.fetchSchedule('Söder');

    expect(classes.map((item) => item.code), contains('Söder'));
    expect(schedule.isValid, isTrue, reason: schedule.validationError);
    expect(schedule.classCode, 'Söder');
  });

  group('request protection', () {
    test('requires an explicit boolean to trust proxy headers', () {
      expect(ProxyConfig.fromEnvironment({}).trustProxyHeaders, isFalse);
      expect(
        ProxyConfig.fromEnvironment({
          'TRUST_PROXY_HEADERS': 'true',
          'TRUSTED_PROXY_ADDRESSES': '192.0.2.10',
        }).trustProxyHeaders,
        isTrue,
      );
      expect(
        ProxyConfig.fromEnvironment({'TRUST_PROXY_HEADERS': 'false'})
            .trustProxyHeaders,
        isFalse,
      );
      expect(
        () => ProxyConfig.fromEnvironment({'TRUST_PROXY_HEADERS': 'yes'}),
        throwsFormatException,
      );
      expect(
        () => ProxyConfig.fromEnvironment({'TRUST_PROXY_HEADERS': 'true'}),
        throwsFormatException,
      );
    });

    test('bounds the number of tracked rate-limit clients', () {
      final limiter = SlidingWindowRateLimiter(
        requestsPerWindow: 1,
        maxTrackedClients: 2,
      );

      limiter.check('192.0.2.1');
      limiter.check('192.0.2.2');
      final overflow = limiter.check('192.0.2.3');

      expect(overflow.allowed, isFalse);
      expect(limiter.trackedClientCount, 2);
      expect(limiter.check('192.0.2.1').allowed, isFalse);
    });

    test('rate limits requests from one client', () async {
      final handler = _handler(
        FakeGtcUpstream(),
        config: const ProxyConfig(rateLimitPerMinute: 1),
      );

      final first = await handler.handle(_request('/api/gtc/classes'));
      final second = await handler.handle(_request('/api/gtc/classes'));

      expect(first.statusCode, 200);
      expect(second.statusCode, 429);
      expect(_errorCode(second), 'rate_limit_exceeded');
      expect(second.headers['Retry-After'], isNotEmpty);
      expect(second.headers['Cache-Control'], 'no-store');
    });

    test(
      'rate limits distinct forwarded clients in separate buckets',
      () async {
        final handler = _handler(
          FakeGtcUpstream(),
          config: const ProxyConfig(
            rateLimitPerMinute: 1,
            trustProxyHeaders: true,
            trustedProxyAddresses: ['192.0.2.10'],
          ),
        );

        final firstClient = await handler.handle(
          _request('/api/gtc/classes', headers: {'x-real-ip': '203.0.113.10'}),
        );
        final secondClient = await handler.handle(
          _request('/api/gtc/classes', headers: {'x-real-ip': '203.0.113.20'}),
        );
        final repeatedFirstClient = await handler.handle(
          _request('/api/gtc/classes', headers: {'x-real-ip': '203.0.113.10'}),
        );

        expect(firstClient.statusCode, 200);
        expect(secondClient.statusCode, 200);
        expect(repeatedFirstClient.statusCode, 429);
      },
    );

    test(
      'uses X-Forwarded-For when trusted proxy headers are enabled',
      () async {
        final handler = _handler(
          FakeGtcUpstream(),
          config: const ProxyConfig(
            rateLimitPerMinute: 1,
            trustProxyHeaders: true,
            trustedProxyAddresses: ['192.0.2.10'],
          ),
        );

        final firstClient = await handler.handle(
          _request(
            '/api/gtc/classes',
            headers: {'x-forwarded-for': '198.51.100.10'},
          ),
        );
        final secondClient = await handler.handle(
          _request(
            '/api/gtc/classes',
            headers: {'x-forwarded-for': '198.51.100.20'},
          ),
        );
        final repeatedFirstClient = await handler.handle(
          _request(
            '/api/gtc/classes',
            headers: {'x-forwarded-for': '198.51.100.10'},
          ),
        );

        expect(firstClient.statusCode, 200);
        expect(secondClient.statusCode, 200);
        expect(repeatedFirstClient.statusCode, 429);
      },
    );

    test('ignores forwarded headers from an untrusted peer', () async {
      final handler = _handler(
        FakeGtcUpstream(),
        config: const ProxyConfig(
          rateLimitPerMinute: 1,
          trustProxyHeaders: true,
          trustedProxyAddresses: ['192.0.2.10'],
        ),
      );

      final first = await handler.handle(
        _request(
          '/api/gtc/classes',
          headers: {'x-real-ip': '203.0.113.10'},
          remoteAddress: '198.51.100.5',
        ),
      );
      final second = await handler.handle(
        _request(
          '/api/gtc/classes',
          headers: {'x-real-ip': '203.0.113.20'},
          remoteAddress: '198.51.100.5',
        ),
      );

      expect(first.statusCode, 200);
      expect(second.statusCode, 429);
    });

    test(
      'ignores forwarded client headers unless explicitly trusted',
      () async {
        final handler = _handler(
          FakeGtcUpstream(),
          config: const ProxyConfig(rateLimitPerMinute: 1),
        );

        final firstClient = await handler.handle(
          _request(
            '/api/gtc/classes',
            headers: {
              'x-real-ip': '203.0.113.10',
              'x-forwarded-for': '203.0.113.10',
            },
          ),
        );
        final secondClient = await handler.handle(
          _request(
            '/api/gtc/classes',
            headers: {
              'x-real-ip': '203.0.113.20',
              'x-forwarded-for': '203.0.113.20',
            },
          ),
        );

        expect(firstClient.statusCode, 200);
        expect(secondClient.statusCode, 429);
      },
    );

    test('returns 503 when the concurrency limit is reached', () async {
      final upstream = BlockingGtcUpstream();
      final handler = _handler(
        upstream,
        config: const ProxyConfig(maxConcurrentRequests: 1),
      );

      final firstRequest = handler.handle(_request('/api/gtc/classes'));
      await upstream.started.future;
      final secondResponse = await handler.handle(_request('/api/gtc/classes'));

      upstream.release.complete();
      final firstResponse = await firstRequest;
      expect(firstResponse.statusCode, 200);
      expect(secondResponse.statusCode, 503);
      expect(_errorCode(secondResponse), 'service_busy');
      expect(secondResponse.headers['Cache-Control'], 'no-store');
    });
  });

  test('serves routes through the dart:io server', () async {
    final handler = _handler(
      FakeGtcUpstream(
        classes: const [GtcClass(code: 'A123', displayName: 'Kurs A')],
      ),
    );
    final server = await GtcProxyServer.bind(
      handler: handler,
      address: InternetAddress.loopbackIPv4,
      port: 0,
    );
    final serving = server.serve();
    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await server.close(force: true);
      await serving;
    });

    final healthRequest = await client.getUrl(
      Uri.parse('http://127.0.0.1:${server.port}/health'),
    );
    final healthResponse = await healthRequest.close();
    final healthBody = await healthResponse.transform(utf8.decoder).join();

    final classesRequest = await client.getUrl(
      Uri.parse('http://127.0.0.1:${server.port}/api/gtc/classes'),
    );
    final classesResponse = await classesRequest.close();
    final classesBody = await classesResponse.transform(utf8.decoder).join();

    expect(healthResponse.statusCode, 200);
    expect(jsonDecode(healthBody)['status'], 'ok');
    expect(classesResponse.statusCode, 200);
    expect(jsonDecode(classesBody), {
      'classes': [
        {'code': 'A123', 'displayName': 'Kurs A'},
      ],
    });
  });
}

GtcProxyHandler _handler(
  GtcUpstream upstream, {
  ProxyConfig config = const ProxyConfig(),
  Now? now,
}) {
  return GtcProxyHandler(upstream: upstream, config: config, now: now);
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

final class FakeGtcUpstream implements GtcUpstream {
  final List<GtcClass> classes;
  final Map<String, GtcSchedule> schedules;
  Object? error;
  Object? scheduleError;

  int classCalls = 0;
  int scheduleCalls = 0;
  final List<String> requestedClassCodes = [];

  FakeGtcUpstream({
    this.classes = const [],
    this.schedules = const {},
    this.error,
    this.scheduleError,
  });

  @override
  Future<List<GtcClass>> fetchClasses() async {
    classCalls += 1;
    if (error case final failure?) throw failure;
    return classes;
  }

  @override
  Future<GtcSchedule> fetchSchedule(String classCode) async {
    scheduleCalls += 1;
    requestedClassCodes.add(classCode);
    if (scheduleError case final failure?) throw failure;
    return schedules[classCode] ??
        GtcSchedule(
          clazz: GtcClass(code: classCode, displayName: classCode),
          items: const [],
        );
  }
}

final class BlockingGtcUpstream implements GtcUpstream {
  final Completer<void> started = Completer<void>();
  final Completer<void> release = Completer<void>();

  @override
  Future<List<GtcClass>> fetchClasses() async {
    if (!started.isCompleted) started.complete();
    await release.future;
    return const [];
  }

  @override
  Future<GtcSchedule> fetchSchedule(String classCode) async {
    await release.future;
    return GtcSchedule(
      clazz: GtcClass(code: classCode, displayName: classCode),
      items: const [],
    );
  }
}
