import 'dart:async';
import 'dart:convert';

import 'package:flow_gtc/flow_gtc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  group('GTC class-code validation', () {
    test('accepts Unicode letters and numbers', () {
      expect(isValidGtcClassCode('Söder'), isTrue);
      expect(isValidGtcClassCode('In1'), isTrue);
      expect(gtcClassCodePattern.hasMatch('Söder'), isTrue);
      expect(gtcScheduleUrl('Söder').queryParameters['klass'], 'Söder');
    });

    test('rejects empty, whitespace, separators, and control characters', () {
      const invalidCodes = <String>[
        '',
        ' ',
        'In 1',
        '\tIn1',
        'In1\n',
        'In/1',
        r'In\1',
        'In1\u0000',
        'In1\u001f',
        'In-1',
        'course.name',
      ];

      for (final classCode in invalidCodes) {
        expect(
          isValidGtcClassCode(classCode),
          isFalse,
          reason: 'Unexpectedly accepted ${jsonEncode(classCode)}.',
        );
      }
    });

    test('rejects overlong class codes', () {
      final maximum = List<String>.filled(maxGtcClassCodeLength, 'a').join();
      final overlong = List<String>.filled(
        maxGtcClassCodeLength + 1,
        'a',
      ).join();

      expect(isValidGtcClassCode(maximum), isTrue);
      expect(isValidGtcClassCode(overlong), isFalse);
    });
  });

  group('GtcScheduleClient', () {
    test(
      'direct and proxy clients can be used through the interface',
      () async {
        final directHttpClient = MockClient((request) async {
          if (request.url.path.endsWith('provschema.asp')) {
            return http.Response(
              '<a href="kalender.asp?klass=In1">In1></a>',
              200,
            );
          }
          return http.Response(_oneActivitySchedule, 200);
        });
        final proxyHttpClient = MockClient((request) async {
          if (request.url.path.endsWith('/classes')) {
            return http.Response(
              jsonEncode(<String, Object?>{
                'classes': <Object?>[
                  <String, Object?>{'code': 'In1', 'displayName': 'In1>'},
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode(<String, Object?>{
              'classCode': 'In1',
              'items': <Object?>[],
            }),
            200,
          );
        });
        final direct = GtcClient(client: directHttpClient);
        final proxy = ProxyGtcClient(client: proxyHttpClient);
        final GtcScheduleClient directClient = direct;
        final GtcScheduleClient proxyClient = proxy;

        expect((await directClient.fetchClasses()).single.code, 'In1');
        expect((await directClient.fetchSchedule('In1')).classCode, 'In1');
        expect((await proxyClient.fetchClasses()).single.code, 'In1');
        expect((await proxyClient.fetchSchedule('In1')).classCode, 'In1');
      },
    );
  });

  group('direct GTC client', () {
    test(
      'uses the exact upstream class-list URL and decodes Latin-1',
      () async {
        late Uri requestedUri;
        final client = MockClient((request) async {
          requestedUri = request.url;
          final bytes = const Latin1Codec().encode(
            '<a href="kalender.asp?klass=Söder">Söder></a>',
          );
          return http.Response.bytes(
            bytes,
            200,
            headers: <String, String>{
              'content-type': 'text/html; charset=utf-8',
            },
          );
        });

        final classes = await fetchGtcClasses(client: client);

        expect(requestedUri, Uri.parse(gtcClassesUrl));
        expect(
          requestedUri,
          Uri.parse('https://www.gtc.com/provschema/provschema.asp'),
        );
        expect(classes.single.code, 'Söder');
        expect(classes.single.displayName, 'Söder>');
      },
    );

    test(
      'uses the exact schedule URL and decodes Swedish characters',
      () async {
        late Uri requestedUri;
        final client = MockClient((request) async {
          requestedUri = request.url;
          final bytes = const Latin1Codec().encode(_oneActivitySchedule);
          return http.Response.bytes(bytes, 200);
        });

        final schedule = await fetchGtcSchedule(
          classCode: 'In1',
          client: client,
        );

        expect(requestedUri, gtcScheduleUrl('In1'));
        expect(
          requestedUri,
          Uri.parse('https://www.gtc.com/provschema/kalender.asp?klass=In1'),
        );
        expect(schedule.isValid, isTrue, reason: schedule.validationError);
        expect(schedule.items.single.activity.title, 'Människans i industrin');
      },
    );

    test('keeps the optional referenceDate on the direct client', () async {
      final client = MockClient(
        (_) async => http.Response(_oneActivityScheduleWithoutTimestamp, 200),
      );
      final direct = GtcClient(client: client, now: () => DateTime(2030));

      final schedule = await direct.fetchSchedule(
        'In1',
        referenceDate: DateTime(2026, 9, 2),
      );

      expect(schedule.isValid, isTrue, reason: schedule.validationError);
      expect(schedule.items.single.date, DateTime(2026, 9, 3));
    });

    test('exposes a directly constructible client', () async {
      late Uri requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response('<a href="kalender.asp?klass=In1">In1></a>', 200);
      });
      final direct = GtcClient(client: client);

      final classes = await direct.fetchClasses();

      expect(classes.single.code, 'In1');
      expect(requestedUri, Uri.parse(gtcClassesUrl));
      direct.close();

      final alias = DirectGtcClient(client: client);
      expect(alias, isA<GtcClient>());
      alias.close();
    });

    test('supports a custom base URL for deterministic test servers', () async {
      late Uri requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response('<a href="kalender.asp?klass=In1">In1></a>', 200);
      });

      await fetchGtcClasses(
        baseUrl: 'http://127.0.0.1:8080/provschema/',
        client: client,
      );

      expect(
        requestedUri,
        Uri.parse('http://127.0.0.1:8080/provschema/provschema.asp'),
      );
    });

    test('throws a parse exception for malformed upstream HTML', () async {
      final client = MockClient(
        (_) async => http.Response(_truncatedSchedule, 200),
      );

      await expectLater(
        fetchGtcSchedule(classCode: 'In1', client: client),
        throwsA(
          isA<GtcParseException>().having(
            (error) => error.validationError,
            'validationError',
            contains('instead of seven'),
          ),
        ),
      );
    });

    test('reports HTTP failures as typed GTC exceptions', () async {
      final client = MockClient((_) async => http.Response('Unavailable', 503));

      await expectLater(
        fetchGtcClasses(client: client),
        throwsA(
          isA<GtcHttpException>().having(
            (error) => error.statusCode,
            'statusCode',
            503,
          ),
        ),
      );
    });

    test('reports request timeouts as typed GTC exceptions', () async {
      final client = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        return http.Response('late', 200);
      });

      await expectLater(
        fetchGtcClasses(
          client: client,
          timeout: const Duration(milliseconds: 1),
        ),
        throwsA(isA<GtcTimeoutException>()),
      );
    });

    test('reports network failures as typed GTC exceptions', () async {
      final client = MockClient((_) async {
        throw http.ClientException('connection failed');
      });

      await expectLater(
        fetchGtcClasses(client: client),
        throwsA(isA<GtcException>()),
      );
    });

    test('rejects invalid inputs', () async {
      expect(() => GtcClient(baseUrl: 'not-a-url'), throwsArgumentError);
      expect(
        () => GtcClient(baseUrl: 'https://user:password@example.test'),
        throwsArgumentError,
      );
      expect(
        () => ProxyGtcClient(baseUrl: 'https://user:password@example.test'),
        throwsArgumentError,
      );
      expect(() => gtcScheduleUrl(' '), throwsArgumentError);

      final client = MockClient((_) async => http.Response('', 200));
      final direct = GtcClient(client: client);
      final overlong = List<String>.filled(
        maxGtcClassCodeLength + 1,
        'a',
      ).join();
      final invalidCodes = <String>[
        '',
        ' ',
        'In 1',
        'In/1',
        r'In\1',
        'In1\u0000',
        overlong,
      ];

      for (final classCode in invalidCodes) {
        await expectLater(
          direct.fetchSchedule(classCode),
          throwsArgumentError,
          reason: 'Unexpectedly accepted ${jsonEncode(classCode)}.',
        );
      }
    });
  });

  group('ProxyGtcClient', () {
    test('reads classes from /api/gtc/classes', () async {
      late Uri requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          jsonEncode(<String, Object?>{
            'classes': <Object?>[
              <String, Object?>{'code': 'In1', 'displayName': 'In1>'},
            ],
          }),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
      final proxy = ProxyGtcClient(
        baseUrl: 'http://localhost:8080',
        client: client,
      );

      final classes = await proxy.fetchClasses();

      expect(requestedUri, Uri.parse('http://localhost:8080/api/gtc/classes'));
      expect(classes.single.code, 'In1');
    });

    test('preserves a non-root base path in proxy routes', () async {
      final requestedUris = <Uri>[];
      final client = MockClient((request) async {
        requestedUris.add(request.url);
        if (request.url.path.endsWith('/classes')) {
          return http.Response(
            jsonEncode(<String, Object?>{
              'classes': <Object?>[
                <String, Object?>{'code': 'In1', 'displayName': 'In1>'},
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, Object?>{
            'classCode': 'In1',
            'items': <Object?>[],
          }),
          200,
        );
      });
      final proxy = ProxyGtcClient(
        baseUrl: 'http://localhost:8080/flow/',
        client: client,
      );

      await proxy.fetchClasses();
      await proxy.fetchSchedule('In1');

      expect(requestedUris, <Uri>[
        Uri.parse('http://localhost:8080/flow/api/gtc/classes'),
        Uri.parse('http://localhost:8080/flow/api/gtc/schedules/In1'),
      ]);
    });

    test('accepts an exact /api/gtc API base without duplicating it', () async {
      final requestedUris = <Uri>[];
      final client = MockClient((request) async {
        requestedUris.add(request.url);
        if (request.url.path.endsWith('/classes')) {
          return http.Response(
            jsonEncode(<String, Object?>{
              'classes': <Object?>[
                <String, Object?>{'code': 'In1', 'displayName': 'In1>'},
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, Object?>{
            'classCode': 'In1',
            'items': <Object?>[],
          }),
          200,
        );
      });
      final proxy = ProxyGtcClient.forApiBase(
        baseUrl: 'https://example.test/api/gtc',
        client: client,
      );

      await proxy.fetchClasses();
      await proxy.fetchSchedule('In1');

      expect(requestedUris, <Uri>[
        Uri.parse('https://example.test/api/gtc/classes'),
        Uri.parse('https://example.test/api/gtc/schedules/In1'),
      ]);
    });

    test('rejects an API base that does not end in /api/gtc', () {
      expect(
        () => ProxyGtcClient.forApiBase(baseUrl: 'https://example.test/custom'),
        throwsArgumentError,
      );
    });

    test('reads a schedule from /api/gtc/schedules/{class}', () async {
      late Uri requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          jsonEncode(<String, Object?>{
            'classCode': 'In1',
            'items': <Object?>[
              <String, Object?>{
                'date': '2026-09-01T00:00:00.000',
                'activity': <String, Object?>{
                  'id': 'registered:2026-08-18T10:58:37|0',
                  'title': 'Music and Lyrics',
                  'type': 'submission',
                  'typeLabel': 'Inlämning',
                  'teacher': 'Susanne Larsson',
                  'registrationTimestamp': '2026-08-18T10:58:37.000',
                  'categories': <String>['Inlämning', 'Presentation'],
                  'combinedTypes': <String>['Presentation'],
                },
              },
            ],
          }),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
      final proxy = ProxyGtcClient(
        baseUrl: 'http://localhost:8080',
        client: client,
      );

      final schedule = await proxy.fetchSchedule('In1');

      expect(
        requestedUri,
        Uri.parse('http://localhost:8080/api/gtc/schedules/In1'),
      );
      expect(schedule.classCode, 'In1');
      expect(schedule.items.single.activity.type, GtcActivityType.submission);
      expect(schedule.items.single.activity.combinedTypes, <GtcActivityType>[
        GtcActivityType.presentation,
      ]);
    });

    test('encodes a Unicode class code as one path segment', () async {
      late Uri requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          jsonEncode(<String, Object?>{
            'classCode': 'Söder',
            'items': <Object?>[],
          }),
          200,
        );
      });
      final proxy = ProxyGtcClient(client: client);

      await proxy.fetchSchedule('Söder');

      expect(
        requestedUri.toString(),
        'http://localhost:8080/api/gtc/schedules/S%C3%B6der',
      );
    });

    test('reports proxy HTTP failures as typed GTC exceptions', () async {
      final client = MockClient((_) async => http.Response('missing', 404));
      final proxy = ProxyGtcClient(
        baseUrl: 'http://localhost:8080',
        client: client,
      );

      await expectLater(
        proxy.fetchSchedule('missing'),
        throwsA(
          isA<GtcHttpException>().having(
            (error) => error.statusCode,
            'statusCode',
            404,
          ),
        ),
      );
    });

    test('exposes the proxy JSON error envelope', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(<String, Object?>{
            'error': <String, Object?>{
              'code': 'invalid_class_code',
              'message': 'The requested class code is invalid.',
            },
          }),
          400,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        ),
      );
      final proxy = ProxyGtcClient(client: client);

      await expectLater(
        proxy.fetchSchedule('In1'),
        throwsA(
          isA<GtcHttpException>()
              .having(
                (error) => error.errorCode,
                'errorCode',
                'invalid_class_code',
              )
              .having(
                (error) => error.message,
                'message',
                'The requested class code is invalid.',
              )
              .having((error) => error.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('reports invalid proxy JSON as a parse exception', () async {
      final client = MockClient((_) async => http.Response('{not-json', 200));
      final proxy = ProxyGtcClient(client: client);

      await expectLater(
        proxy.fetchClasses(),
        throwsA(isA<GtcParseException>()),
      );
    });

    test(
      'reports an invalid class-list payload as a parse exception',
      () async {
        final client = MockClient((_) async => http.Response('{}', 200));
        final proxy = ProxyGtcClient(client: client);

        await expectLater(
          proxy.fetchClasses(),
          throwsA(isA<GtcParseException>()),
        );
      },
    );

    test('rejects invalid class codes in a proxy class list', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(<String, Object?>{
            'classes': <Object?>[
              <String, Object?>{'code': '../T1b', 'displayName': 'Invalid'},
            ],
          }),
          200,
        ),
      );
      final proxy = ProxyGtcClient(client: client);

      await expectLater(
        proxy.fetchClasses(),
        throwsA(isA<GtcParseException>()),
      );
    });

    test('reports an invalid schedule payload as a parse exception', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'classCode': 'In1',
            'items': <Object?>[],
            'isValid': false,
            'validationError': 'Malformed upstream schedule.',
          }),
          200,
        );
      });
      final proxy = ProxyGtcClient(client: client);

      await expectLater(
        proxy.fetchSchedule('In1'),
        throwsA(isA<GtcParseException>()),
      );
    });

    test('rejects a schedule for a different class', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(<String, Object?>{
            'classCode': 'Other',
            'items': <Object?>[],
          }),
          200,
        ),
      );
      final proxy = ProxyGtcClient(client: client);

      await expectLater(
        proxy.fetchSchedule('In1'),
        throwsA(
          isA<GtcParseException>()
              .having((error) => error.classCode, 'classCode', 'In1')
              .having(
                (error) => error.validationError,
                'validationError',
                contains('Other'),
              ),
        ),
      );
    });

    test(
      'rejects invalid proxy class codes before sending a request',
      () async {
        var requestSent = false;
        final client = MockClient((_) async {
          requestSent = true;
          return http.Response('', 200);
        });
        final proxy = ProxyGtcClient(client: client);
        final overlong = List<String>.filled(
          maxGtcClassCodeLength + 1,
          'a',
        ).join();

        for (final classCode in <String>[
          '',
          ' ',
          'In 1',
          'In/1',
          r'In\1',
          'In1\u0000',
          overlong,
        ]) {
          await expectLater(
            proxy.fetchSchedule(classCode),
            throwsArgumentError,
            reason: 'Unexpectedly accepted ${jsonEncode(classCode)}.',
          );
        }
        expect(requestSent, isFalse);
      },
    );

    test('reports proxy timeouts and network failures', () async {
      final timeoutClient = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        return http.Response('late', 200);
      });
      final timeoutProxy = ProxyGtcClient(
        client: timeoutClient,
        timeout: const Duration(milliseconds: 1),
      );
      await expectLater(
        timeoutProxy.fetchClasses(),
        throwsA(isA<GtcTimeoutException>()),
      );

      final networkClient = MockClient((_) async {
        throw http.ClientException('connection failed');
      });
      final networkProxy = ProxyGtcClient(client: networkClient);
      await expectLater(
        networkProxy.fetchClasses(),
        throwsA(isA<GtcException>()),
      );
    });
  });
}

const String _oneActivitySchedule = '''
<html><body><table>
<tr><td valign=top><a>v.36</a></td>
<td valign=top width=250>Mån 31/8</td>
<td valign=top width=250>Tis 1/9</td>
<td valign=top width=250>Ons 2/9</td>
<td valign=top width=250>Tor 3/9<br><span class=normalröd><b>Prov</b></span><br>Människans i industrin<br><i>Anita Larsson</i><div class=tooltip><span class=tooltiptext>Registreringstidpunkt:<br>2026-08-18 10:06:25</span></div></td>
<td valign=top width=250>Fre 4/9</td>
<td valign=top width=250>Lör 5/9</td>
<td valign=top width=250>Sön 6/9</td>
</tr></table></body></html>
''';

const String _oneActivityScheduleWithoutTimestamp = '''
<html><body><table>
<tr><td valign=top><a>v.36</a></td>
<td valign=top width=250>Mån 31/8</td>
<td valign=top width=250>Tis 1/9</td>
<td valign=top width=250>Ons 2/9</td>
<td valign=top width=250>Tor 3/9<br><span class=normalröd><b>Prov</b></span><br>Provets innehåll</td>
<td valign=top width=250>Fre 4/9</td>
<td valign=top width=250>Lör 5/9</td>
<td valign=top width=250>Sön 6/9</td>
</tr></table></body></html>
''';

const String _truncatedSchedule = '''
<html><body><table>
<tr><td valign=top><a>v.36</a></td>
<td valign=top width=250>Mån 31/8</td>
<td valign=top width=250>Tis 1/9</td>
<td valign=top width=250>Ons 2/9</td>
<td valign=top width=250>Tor 3/9</td>
<td valign=top width=250>Fre 4/9</td>
<td valign=top width=250>Lör 5/9</td>
</tr></table></body></html>
''';
