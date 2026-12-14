import 'dart:convert';

import 'package:flow_skola24/flow_skola24.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

void main() {
  group('ProxySkola24Client', () {
    test('fetches the class list from the proxy', () async {
      final requests = <Uri>[];
      final client = ProxySkola24Client.forApiBase(
        baseUrl: 'https://proxy.example.com/api/skola24',
        client: _FakeHttpClient((request) {
          requests.add(request.url);
          return http.Response(
            jsonEncode({
              'classes': [
                {'groupGuid': 'guid-t1cs', 'groupName': 'T1cs'},
              ],
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final classes = await client.fetchClasses('scope', 'host', 'unit');

      expect(classes, hasLength(1));
      expect(classes.single.groupName, 'T1cs');
      expect(classes.single.groupGuid, 'guid-t1cs');
      expect(
        requests.single.toString(),
        'https://proxy.example.com/api/skola24/classes',
      );
    });

    test('fetches a class schedule for one week', () async {
      final requests = <Uri>[];
      final client = ProxySkola24Client.forApiBase(
        baseUrl: 'https://proxy.example.com/api/skola24',
        client: _FakeHttpClient((request) {
          requests.add(request.url);
          return http.Response(
            jsonEncode({
              'lessons': [
                {
                  'guidId': 'lesson-1',
                  'texts': ['Programmering 1', 'SJK', 'T13'],
                  'name': 'Programmering 1',
                  'teacher': 'SJK',
                  'location': 'T13',
                  'dayOfWeekNumber': 1,
                  'start': '2026-11-23T08:10:00.000',
                  'end': '2026-11-23T11:30:00.000',
                  'blockName': '',
                },
              ],
              'lastPublished': null,
              'validationMessages': <String>[],
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final result = await client.fetchLessonsInRange(
        scope: 'scope',
        host: 'host',
        unitGuid: 'unit',
        schoolYearGuid: 'year',
        selectionType: Skola24SelectionType.classGuid,
        selection: 'guid-t1cs',
        from: DateTime(2026, 11, 23),
        to: DateTime(2026, 11, 29),
      );

      expect(result.lessons, hasLength(1));
      final lesson = result.lessons.single;
      expect(lesson.guidId, 'lesson-1');
      expect(lesson.name, 'Programmering 1');
      expect(lesson.teacher, 'SJK');
      expect(lesson.location, 'T13');
      expect(lesson.start, DateTime(2026, 11, 23, 8, 10));
      expect(lesson.end, DateTime(2026, 11, 23, 11, 30));
      expect(
        requests.single.toString(),
        'https://proxy.example.com/api/skola24/schedules/guid-t1cs'
        '?week=48&year=2026',
      );
    });

    test('fetches a personal schedule from the person route', () async {
      final requests = <Uri>[];
      final client = ProxySkola24Client.forApiBase(
        baseUrl: 'https://proxy.example.com/api/skola24',
        client: _FakeHttpClient((request) {
          requests.add(request.url);
          return http.Response(
            jsonEncode({'lessons': <Object?>[], 'validationMessages': <String>[]}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      await client.fetchLessonsInRange(
        scope: 'scope',
        host: 'host',
        unitGuid: 'unit',
        schoolYearGuid: 'year',
        selectionType: Skola24SelectionType.person,
        selection: 'T1cs',
        from: DateTime(2026, 11, 23),
        to: DateTime(2026, 11, 29),
      );

      expect(
        requests.single.toString(),
        'https://proxy.example.com/api/skola24/persons/T1cs?week=48&year=2026',
      );
    });

    test('fetches every week of a range', () async {
      final requests = <Uri>[];
      final client = ProxySkola24Client.forApiBase(
        baseUrl: 'https://proxy.example.com/api/skola24',
        client: _FakeHttpClient((request) {
          requests.add(request.url);
          return http.Response(
            jsonEncode({'lessons': <Object?>[], 'validationMessages': <String>[]}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      await client.fetchLessonsInRange(
        scope: 'scope',
        host: 'host',
        unitGuid: 'unit',
        schoolYearGuid: 'year',
        selectionType: Skola24SelectionType.classGuid,
        selection: 'guid-t1cs',
        from: DateTime(2026, 11, 23),
        to: DateTime(2026, 12, 6),
      );

      // The 23rd of November is the Monday of ISO week 48 and the 6th of
      // December is the Sunday of ISO week 49, so two weeks are requested.
      expect(requests, hasLength(2));
      expect(requests[0].queryParameters['week'], '48');
      expect(requests[1].queryParameters['week'], '49');
      expect(requests.every((uri) => uri.queryParameters['year'] == '2026'), isTrue);
    });

    test('fetches three weeks when the range spans three ISO weeks', () async {
      final requests = <Uri>[];
      final client = ProxySkola24Client.forApiBase(
        baseUrl: 'https://proxy.example.com/api/skola24',
        client: _FakeHttpClient((request) {
          requests.add(request.url);
          return http.Response(
            jsonEncode({'lessons': <Object?>[], 'validationMessages': <String>[]}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      await client.fetchLessonsInRange(
        scope: 'scope',
        host: 'host',
        unitGuid: 'unit',
        schoolYearGuid: 'year',
        selectionType: Skola24SelectionType.classGuid,
        selection: 'guid-t1cs',
        from: DateTime(2026, 11, 23),
        to: DateTime(2026, 12, 13),
      );

      expect(requests, hasLength(3));
      expect(requests[0].queryParameters['week'], '48');
      expect(requests[1].queryParameters['week'], '49');
      expect(requests[2].queryParameters['week'], '50');
      expect(requests.every((uri) => uri.queryParameters['year'] == '2026'), isTrue);
    });

    test('reports a validation message from the proxy', () async {
      final client = ProxySkola24Client.forApiBase(
        baseUrl: 'https://proxy.example.com/api/skola24',
        client: _FakeHttpClient((request) {
          return http.Response(
            jsonEncode({
              'lessons': <Object?>[],
              'validationMessages': ['Felaktigt ID'],
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final result = await client.fetchLessonsInRange(
        scope: 'scope',
        host: 'host',
        unitGuid: 'unit',
        schoolYearGuid: 'year',
        selectionType: Skola24SelectionType.person,
        selection: 'NOPE',
        from: DateTime(2026, 11, 23),
        to: DateTime(2026, 11, 29),
      );

      expect(result.validationMessages, ['Felaktigt ID']);
      expect(result.hasError, isTrue);
    });

    test('throws when the proxy returns an error envelope', () async {
      final client = ProxySkola24Client.forApiBase(
        baseUrl: 'https://proxy.example.com/api/skola24',
        client: _FakeHttpClient((request) {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'invalid_week',
                'message': 'The week must be valid.',
              },
            }),
            400,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      await expectLater(
        client.fetchClasses('scope', 'host', 'unit'),
        throwsA(
          isA<Skola24Exception>().having(
            (error) => error.message,
            'message',
            contains('The week must be valid.'),
          ),
        ),
      );
    });

    test('rejects an API base that does not end in /api/skola24', () {
      expect(
        () => ProxySkola24Client.forApiBase(baseUrl: 'https://proxy.example.com'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('appends the canonical route to a deployment origin', () async {
      final requests = <Uri>[];
      final client = ProxySkola24Client(
        baseUrl: 'https://proxy.example.com',
        client: _FakeHttpClient((request) {
          requests.add(request.url);
          return http.Response(
            jsonEncode({'classes': <Object?>[]}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      await client.fetchClasses('scope', 'host', 'unit');

      expect(
        requests.single.toString(),
        'https://proxy.example.com/api/skola24/classes',
      );
    });
  });
}

final class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this.handler);

  final http.Response Function(http.Request request) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = handler(request as http.Request);
    return http.StreamedResponse(
      Stream<List<int>>.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}
