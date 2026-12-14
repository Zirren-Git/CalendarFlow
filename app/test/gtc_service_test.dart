import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flow/api/storage/gtc/service.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/services/database.dart';
import 'package:flow_gtc/flow_gtc.dart' as gtc;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _openTestDatabase({
  String name = '',
  int? version,
  FutureOr<void> Function(Database, int, int)? onUpgrade,
  FutureOr<void> Function(Database, int)? onCreate,
}) => databaseFactoryFfi.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(
    version: version,
    onUpgrade: onUpgrade,
    onCreate: onCreate,
    singleInstance: false,
  ),
);

void main() {
  setupAPI();
  sqfliteFfiInit();

  late DatabaseService database;
  late _FakeGtc upstream;
  late GtcService service;
  late DateTime now;

  setUp(() async {
    database = DatabaseService(_openTestDatabase);
    await database.setup('test');
    await database.db.execute('PRAGMA foreign_keys = ON');
    upstream = _FakeGtc();
    now = DateTime(2026, 9, 1, 12);
    service = GtcService(database, client: upstream, now: () => now);
  });

  tearDown(() => database.db.close());

  test('closes a client that owns resources', () {
    final client = _CloseableFakeGtc();
    final closeableService = GtcService(database, client: client);

    closeableService.close();

    expect(client.closed, isTrue);
  });

  test('fetches classes and stores schedules as fixed GTC items', () async {
    upstream.classes = <gtc.GtcClass>[
      const gtc.GtcClass(code: 'T1b', displayName: 'T1b'),
    ];
    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[
        _item(
          date: DateTime(2026, 9, 3),
          title: 'Discrete mathematics',
          teacher: 'Ada Lovelace',
          registration: DateTime(2026, 8, 18, 10, 15),
        ),
      ],
    );

    expect(await service.fetchClasses(), hasLength(1));
    final state = await service.synchronize(classCode: 'T1b');

    expect(state.activeScope, 'T1b');
    expect(state.lastAttempt, now.millisecondsSinceEpoch);
    expect(state.lastSuccess, now.millisecondsSinceEpoch);
    expect(state.retryCount, 0);
    expect(state.nextRetry, isNull);
    expect(state.lastError, isNull);

    final rows = await _calendarItems(database);
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row['runtimeType'], 'FixedCalendarItem');
    expect(row['name'], 'Discrete mathematics');
    expect(
      row['description'],
      'Prov\nDiscrete mathematics\nLärare: Ada Lovelace\n'
      'Registreringstidpunkt: 2026-08-18 10:15',
    );
    expect(row['location'], 'GTC');
    expect(row['eventId'], isNull);
    expect(row['status'], 'confirmed');
    expect(row['start'], DateTime(2026, 9, 3).millisecondsSinceEpoch ~/ 1000);
    expect(
      row['end'],
      DateTime(2026, 9, 3, 23, 59).millisecondsSinceEpoch ~/ 1000,
    );

    final provenance = await database.db.query('calendarItemSources');
    expect(provenance, hasLength(1));
    expect(provenance.single['source'], gtcSourceKey);
    expect(provenance.single['scope'], 'T1b');
    final snapshot = jsonDecode(
      provenance.single['snapshot']! as String,
    ) as Map<String, dynamic>;
    expect(snapshot['version'], GtcService.snapshotVersion);
    expect(snapshot['activityId'], 'activity-1');
    expect(snapshot['date'], '2026-09-03');
    expect(snapshot['location'], 'GTC');
    expect(snapshot['status'], 'confirmed');
  });

  test('Unicode class codes are preserved end to end', () async {
    upstream.schedule = _schedule(
      'Söder',
      items: <gtc.GtcScheduleItem>[_item(title: 'Unicode class exam')],
    );

    final state = await service.synchronize(classCode: 'Söder');

    expect(state.activeScope, 'Söder');
    final provenance = await _provenanceRows(database);
    expect(provenance.single['scope'], 'Söder');
    expect(
      (await _calendarItems(database)).single['name'],
      'Unicode class exam',
    );
  });

  test('invalid class codes are rejected before a request is made', () async {
    expect(
      () => service.synchronize(classCode: '../T1b'),
      throwsA(isA<ArgumentError>()),
    );
    expect((await service.getState()).activeScope, isNull);
  });

  test('malformed and network failures preserve the active schedule', () async {
    upstream.schedule = _schedule('T1b');
    await service.synchronize(classCode: 'T1b');
    final originalItems = await _calendarItems(database);
    final originalSuccess = (await service.getState()).lastSuccess;

    upstream.schedule = _schedule(
      'T1b',
      isValid: false,
      validationError: 'The upstream table was truncated.',
    );
    await expectLater(
      service.synchronize(classCode: 'T1b'),
      throwsA(isA<gtc.GtcParseException>()),
    );

    var state = await service.getState();
    expect(state.activeScope, 'T1b');
    expect(state.lastSuccess, originalSuccess);
    expect(state.retryCount, 1);
    expect(
      state.nextRetry,
      now.add(const Duration(minutes: 1)).millisecondsSinceEpoch,
    );
    expect(state.lastError, contains('structural validation'));
    expect(await _calendarItems(database), originalItems);

    upstream.schedule = null;
    upstream.error = const gtc.GtcException('The network is unavailable.');
    await expectLater(
      service.synchronize(classCode: 'T1b'),
      throwsA(isA<gtc.GtcException>()),
    );

    state = await service.getState();
    expect(state.activeScope, 'T1b');
    expect(state.lastSuccess, originalSuccess);
    expect(state.retryCount, 2);
    expect(
      state.nextRetry,
      now.add(const Duration(minutes: 5)).millisecondsSinceEpoch,
    );
    expect(state.lastError, contains('network'));
    expect(await _calendarItems(database), originalItems);
  });

  test(
    'a failed class switch retains the previously installed class',
    () async {
      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[_item(title: 'Old class item')],
      );
      await service.synchronize(classCode: 'T1b');

      upstream.schedule = null;
      upstream.error = const gtc.GtcException('offline');
      await expectLater(
        service.synchronize(classCode: 'T2c'),
        throwsA(isA<gtc.GtcException>()),
      );

      final state = await service.getState();
      expect(state.activeScope, 'T1b');
      expect(state.lastSuccess, now.millisecondsSinceEpoch);
      final rows = await _calendarItems(database);
      expect(rows, hasLength(1));
      expect(rows.single['name'], 'Old class item');
    },
  );

  test(
    'duplicate activity identities are rejected before installation',
    () async {
      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[
          _item(title: 'First'),
          _item(title: 'Second'),
        ],
      );

      await expectLater(
        service.synchronize(classCode: 'T1b'),
        throwsA(isA<gtc.GtcParseException>()),
      );
      expect(await _calendarItems(database), isEmpty);
      expect((await service.getState()).lastError, contains('duplicate'));
    },
  );

  test('a valid empty schedule clears the active GTC items', () async {
    upstream.schedule = _schedule('T1b');
    await service.synchronize(classCode: 'T1b');
    expect(await _calendarItems(database), hasLength(1));

    upstream.schedule = _schedule('T1b', items: const []);
    final state = await service.synchronize(classCode: 'T1b');

    expect(state.activeScope, 'T1b');
    expect(state.retryCount, 0);
    expect(state.nextRetry, isNull);
    expect(state.lastError, isNull);
    expect(await _calendarItems(database), isEmpty);
    expect(await _provenanceRows(database), isEmpty);
  });

  test('a successful class switch removes the old scope atomically', () async {
    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[_item(title: 'Old class item')],
    );
    await service.synchronize(classCode: 'T1b');

    await database.db.execute('''
      CREATE TRIGGER reject_new_gtc_item
      BEFORE INSERT ON calendarItems
      WHEN NEW.name = 'New class item'
      BEGIN
        SELECT RAISE(ABORT, 'simulated apply failure');
      END
    ''');
    upstream.schedule = _schedule(
      'T2c',
      items: <gtc.GtcScheduleItem>[_item(title: 'New class item')],
    );

    await expectLater(
      service.synchronize(classCode: 'T2c'),
      throwsA(isA<Exception>()),
    );

    final rows = await _calendarItems(database);
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Old class item');
    expect((await service.getState()).activeScope, 'T1b');

    await database.db.execute('DROP TRIGGER reject_new_gtc_item');
    final state = await service.synchronize(classCode: 'T2c');
    expect(state.activeScope, 'T2c');
    final switchedRows = await _calendarItems(database);
    expect(switchedRows, hasLength(1));
    expect(switchedRows.single['name'], 'New class item');
    expect((await _provenanceRows(database)).single['scope'], 'T2c');
  });

  test('local edits survive unchanged upstream values and are overwritten on change', () async {
    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[
        _item(title: 'Original title', teacher: 'Ada Lovelace'),
      ],
    );
    await service.synchronize(classCode: 'T1b');
    await _updateCalendarItem(
      database,
      name: 'My title',
      description: 'My notes',
    );

    await service.synchronize(classCode: 'T1b');
    var row = (await _calendarItems(database)).single;
    expect(row['name'], 'My title');
    expect(row['description'], 'My notes');

    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[
        _item(title: 'Corrected title', teacher: 'Ada Lovelace'),
      ],
    );
    await service.synchronize(classCode: 'T1b');
    row = (await _calendarItems(database)).single;
    expect(row['name'], 'Corrected title');
    expect(row['description'], contains('Corrected title'));
    expect(row['description'], isNot(contains('My notes')));

    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[
        _item(title: 'Corrected title', teacher: 'Grace Hopper'),
      ],
    );
    await service.synchronize(classCode: 'T1b');
    row = (await _calendarItems(database)).single;
    expect(row['name'], 'Corrected title');
    expect(row['description'], contains('Lärare: Grace Hopper'));
  });

  test(
    'local location and status edits survive an unchanged refresh',
    () async {
      upstream.schedule = _schedule('T1b');
      await service.synchronize(classCode: 'T1b');
      final rows = await _calendarItems(database);
      await database.db.update(
        'calendarItems',
        <String, Object?>{'location': 'Room B12', 'status': 'tentative'},
        where: 'id = ?',
        whereArgs: <Object?>[rows.single['id']],
      );

      await service.synchronize(classCode: 'T1b');

      final updated = (await _calendarItems(database)).single;
      expect(updated['location'], 'Room B12');
      expect(updated['status'], 'tentative');
    },
  );

  test('local date edits survive until the upstream date changes', () async {
    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[
        _item(date: DateTime(2026, 9, 3), title: 'Original title'),
      ],
    );
    await service.synchronize(classCode: 'T1b');
    await _updateCalendarItemTime(
      database,
      start: DateTime(2026, 9, 4, 9),
      end: DateTime(2026, 9, 4, 10),
    );

    await service.synchronize(classCode: 'T1b');
    var row = (await _calendarItems(database)).single;
    expect(
      row['start'],
      DateTime(2026, 9, 4, 9).millisecondsSinceEpoch ~/ 1000,
    );
    expect(row['end'], DateTime(2026, 9, 4, 10).millisecondsSinceEpoch ~/ 1000);

    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[
        _item(date: DateTime(2026, 9, 5), title: 'Original title'),
      ],
    );
    await service.synchronize(classCode: 'T1b');
    row = (await _calendarItems(database)).single;
    expect(row['start'], DateTime(2026, 9, 5).millisecondsSinceEpoch ~/ 1000);
    expect(
      row['end'],
      DateTime(2026, 9, 5, 23, 59).millisecondsSinceEpoch ~/ 1000,
    );
  });

  test(
    'a moved upstream date replaces the date and retains unchanged local edits',
    () async {
      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[
          _item(date: DateTime(2026, 9, 3), title: 'Original title'),
        ],
      );
      await service.synchronize(classCode: 'T1b');
      final originalId =
          (await _calendarItems(database)).single['id']! as Uint8List;
      await _updateCalendarItem(
        database,
        name: 'My title',
        description: 'My notes',
      );

      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[
          _item(date: DateTime(2026, 9, 5), title: 'Original title'),
        ],
      );
      await service.synchronize(classCode: 'T1b');

      final rows = await _calendarItems(database);
      expect(rows, hasLength(1));
      expect(rows.single['id'], isNot(originalId));
      expect(rows.single['name'], 'My title');
      expect(rows.single['description'], 'My notes');
      expect(
        rows.single['start'],
        DateTime(2026, 9, 5).millisecondsSinceEpoch ~/ 1000,
      );
      expect(
        rows.single['end'],
        DateTime(2026, 9, 5, 23, 59).millisecondsSinceEpoch ~/ 1000,
      );
      final snapshot = jsonDecode(
        (await _provenanceRows(database)).single['snapshot']! as String,
      ) as Map<String, dynamic>;
      expect(snapshot['date'], '2026-09-05');
    },
  );

  test(
    'a moved activity with a changed upstream identity keeps local edits',
    () async {
      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[
          _item(date: DateTime(2026, 9, 3), title: 'Original title'),
        ],
      );
      await service.synchronize(classCode: 'T1b');
      await _updateCalendarItem(
        database,
        name: 'My title',
        description: 'My notes',
      );

      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[
          _item(
            date: DateTime(2026, 9, 5),
            title: 'Original title',
            id: 'activity-moved',
          ),
        ],
      );
      await service.synchronize(classCode: 'T1b');

      final rows = await _calendarItems(database);
      expect(rows, hasLength(1));
      expect(rows.single['name'], 'My title');
      expect(rows.single['description'], 'My notes');
      expect(
        rows.single['start'],
        DateTime(2026, 9, 5).millisecondsSinceEpoch ~/ 1000,
      );
      expect(
        (await _provenanceRows(database)).single['upstreamId'],
        'activity-moved',
      );
    },
  );

  test('a locally deleted GTC entry is restored on the next success', () async {
    upstream.schedule = _schedule('T1b');
    await service.synchronize(classCode: 'T1b');
    final originalId =
        (await _calendarItems(database)).single['id']! as Uint8List;

    await database.db.delete(
      'calendarItems',
      where: 'id = ?',
      whereArgs: <Object?>[originalId],
    );
    expect(await _provenanceRows(database), isEmpty);

    await service.synchronize(classCode: 'T1b');
    final restored = await _calendarItems(database);
    expect(restored, hasLength(1));
    expect(restored.single['id'], isNot(originalId));
    expect(restored.single['name'], 'Exam');
  });

  test(
    'clear and class switches never remove unmanaged calendar items',
    () async {
      upstream.schedule = _schedule('T1b');
      await service.synchronize(classCode: 'T1b');
      final localId = Uint8List.fromList(
        List<int>.generate(16, (index) => 0xa0 + index),
      );
      await database.db.insert('calendarItems', <String, Object?>{
        'runtimeType': 'FixedCalendarItem',
        'id': localId,
        'name': 'Local item',
        'description': '',
        'location': '',
        'eventId': null,
        'start': DateTime(2026, 9, 2).millisecondsSinceEpoch ~/ 1000,
        'end': DateTime(2026, 9, 2, 10).millisecondsSinceEpoch ~/ 1000,
        'status': 'confirmed',
        'repeatType': 'daily',
        'interval': 1,
        'variation': 0,
        'count': 0,
        'until': null,
        'exceptions': null,
      });

      upstream.schedule = _schedule(
        'T2c',
        items: <gtc.GtcScheduleItem>[_item(title: 'Other class')],
      );
      await service.synchronize(classCode: 'T2c');
      var names = (await _calendarItems(database))
          .map((row) => row['name'])
          .toSet();
      expect(names, containsAll(<String>{'Local item', 'Other class'}));

      await service.clear();
      final remaining = await _calendarItems(database);
      expect(remaining, hasLength(1));
      expect(remaining.single['id'], localId);
      expect(remaining.single['name'], 'Local item');
      expect(await _provenanceRows(database), isEmpty);
      expect((await service.getState()).activeScope, isNull);
    },
  );

  test(
    'clear removes provenance even without foreign-key enforcement',
    () async {
      upstream.schedule = _schedule('T1b');
      await service.synchronize(classCode: 'T1b');
      await database.db.execute('PRAGMA foreign_keys = OFF');

      await service.clear();

      expect(await _calendarItems(database), isEmpty);
      expect(await _provenanceRows(database), isEmpty);
      expect((await service.getState()).activeScope, isNull);
    },
  );

  test(
    'synchronization cleans provenance without foreign-key enforcement',
    () async {
      upstream.schedule = _schedule('T1b');
      await service.synchronize(classCode: 'T1b');
      await database.db.execute('PRAGMA foreign_keys = OFF');

      upstream.schedule = _schedule('T1b', items: const []);
      await service.synchronize(classCode: 'T1b');
      expect(await _calendarItems(database), isEmpty);
      expect(await _provenanceRows(database), isEmpty);

      upstream.schedule = _schedule('T1b');
      await service.synchronize(classCode: 'T1b');
      expect(await _calendarItems(database), hasLength(1));
      expect(await _provenanceRows(database), hasLength(1));
    },
  );

  test(
    'due checks cover class changes, intervals, and retry backoff',
    () async {
      expect(
        await service.isDue(classCode: 'T1b', intervalMinutes: 60),
        isTrue,
      );

      upstream.schedule = _schedule('T1b');
      await service.synchronize(classCode: 'T1b');
      expect(
        await service.isDue(
          classCode: 'T1b',
          intervalMinutes: 60,
          now: now.add(const Duration(minutes: 59)),
        ),
        isFalse,
      );
      expect(
        await service.isDue(
          classCode: 'T1b',
          intervalMinutes: 60,
          now: now.add(const Duration(minutes: 60)),
        ),
        isTrue,
      );
      expect(
        await service.isDue(classCode: 'T2c', intervalMinutes: 60),
        isTrue,
      );

      upstream.schedule = null;
      upstream.error = const gtc.GtcException('offline');
      await expectLater(
        service.synchronize(classCode: 'T1b'),
        throwsA(isA<gtc.GtcException>()),
      );
      expect(
        await service.isDue(
          classCode: 'T1b',
          intervalMinutes: 60,
          now: now.add(const Duration(seconds: 30)),
        ),
        isFalse,
      );
      expect(
        await service.isDue(
          classCode: 'T1b',
          intervalMinutes: 60,
          now: now.add(const Duration(minutes: 1)),
        ),
        isTrue,
      );
    },
  );

  test('the first failed attempt observes retry backoff', () async {
    upstream.schedule = null;
    upstream.error = const gtc.GtcException('offline');
    await expectLater(
      service.synchronize(classCode: 'T1b'),
      throwsA(isA<gtc.GtcException>()),
    );

    expect(
      await service.isDue(
        classCode: 'T1b',
        intervalMinutes: 60,
        now: now.add(const Duration(seconds: 30)),
      ),
      isFalse,
    );
    expect(
      await service.isDue(
        classCode: 'T1b',
        intervalMinutes: 60,
        now: now.add(const Duration(minutes: 1)),
      ),
      isTrue,
    );
  });

  test(
    'concurrent runs are prevented and mismatched classes are rejected',
    () async {
      final gate = Completer<void>();
      upstream.gate = gate;
      upstream.schedule = _schedule('T1b');

      final first = service.synchronize(classCode: 'T1b');
      await upstream.started.future;
      expect(service.synchronize(classCode: 'T1b'), same(first));
      await expectLater(
        service.synchronize(classCode: 'T2c'),
        throwsA(isA<StateError>()),
      );

      gate.complete();
      await first;

      upstream.gate = null;
      upstream.schedule = _schedule('T2c');
      await expectLater(
        service.synchronize(classCode: 'T1b'),
        throwsA(isA<gtc.GtcParseException>()),
      );
      expect((await service.getState()).activeScope, 'T1b');
      expect((await _calendarItems(database)).single['name'], 'Exam');
    },
  );

  test('an imported exam reads back with the exam category', () async {
    final diagnostic = DatabaseService(_openTestDatabase);
    await diagnostic.setup('test');
    final fake = _FakeGtc()..schedule = _schedule('T1b');

    await GtcService(diagnostic, client: fake).synchronize(classCode: 'T1b');

    // The import stores the category as the name of the enum, and the value
    // reads back as the exam category, so an imported exam is never reported
    // as uncategorised.
    final raw = await diagnostic.db.query('calendarItems');
    expect(raw.single['category'], CalendarItemCategory.exam.name);
    final items = await diagnostic.calendarItem.getCalendarItems();
    expect(items.single.source.category, CalendarItemCategory.exam);
  });

  test(
    'fetchTests reads the schedule without writing to the calendar',
    () async {
      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[
          _item(id: 'a1', date: DateTime(2026, 9, 3)),
          _item(id: 'a2', date: DateTime(2026, 9, 1), title: 'Inlämning'),
        ],
      );

      final days = await service.fetchTests(classCode: 'T1b');

      // Days oldest first, and the tests within a day follow the timetable.
      expect(days, hasLength(2));
      expect(days.first.date, DateTime(2026, 9, 1));
      expect(days.first.tests.single.name, 'Inlämning');
      expect(days.last.date, DateTime(2026, 9, 3));
      expect(days.last.tests.single.name, 'Exam');
      // The upstream identity is carried, so a later exclusion can be keyed on it.
      expect(days.last.tests.single.activityId, 'a1');

      // Reading the timetable for the tab leaves the calendar untouched.
      expect(await _calendarItems(database), isEmpty);
      expect(await _provenanceRows(database), isEmpty);
    },
  );

  test('an excluded test is not written to the calendar', () async {
    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[
        _item(id: 'a1', title: 'Exam'),
        _item(
          id: 'a2',
          title: 'Inlämning',
          registration: DateTime(2026, 8, 19, 9),
        ),
      ],
    );

    await service.synchronize(classCode: 'T1b');
    expect(await _calendarItems(database), hasLength(2));

    // Only the excluded test is dropped; the other is still imported.
    await service.synchronize(
      classCode: 'T1b',
      excludedActivityIds: const <String>{'a1'},
    );

    final rows = await _calendarItems(database);
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Inlämning');
  });

  test(
    'a test excluded on a later sync is removed from the calendar',
    () async {
      upstream.schedule = _schedule(
        'T1b',
        items: <gtc.GtcScheduleItem>[_item(id: 'a1')],
      );

      await service.synchronize(classCode: 'T1b');
      expect(await _calendarItems(database), hasLength(1));

      await service.synchronize(
        classCode: 'T1b',
        excludedActivityIds: const <String>{'a1'},
      );

      // Otherwise the test the user removed stays in their calendar.
      expect(await _calendarItems(database), isEmpty);
      expect(await _provenanceRows(database), isEmpty);
    },
  );

  test('persisting off removes the tests the calendar already holds', () async {
    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[_item(id: 'a1'), _item(id: 'a2')],
    );

    // The default is to write them, which is what a user who never asked for
    // the tab of their own has always seen.
    await service.synchronize(classCode: 'T1b');
    expect(await _calendarItems(database), hasLength(2));

    // Turning persisting off is what the tests tab asks for: the tests are
    // read on the tab, so the calendar copies have to go.
    await service.synchronize(classCode: 'T1b', persist: false);
    expect(await _calendarItems(database), isEmpty);
    expect(await _provenanceRows(database), isEmpty);
    expect((await service.getState()).activeScope, 'T1b');
  });

  test('turning persisting back on writes them again', () async {
    upstream.schedule = _schedule(
      'T1b',
      items: <gtc.GtcScheduleItem>[_item(id: 'a1')],
    );

    await service.synchronize(classCode: 'T1b', persist: false);
    await service.synchronize(classCode: 'T1b');

    expect(await _calendarItems(database), hasLength(1));
  });
}

final class _CloseableFakeGtc implements gtc.CloseableGtcScheduleClient {
  bool closed = false;

  @override
  void close() => closed = true;

  @override
  Future<List<gtc.GtcClass>> fetchClasses() async => const [];

  @override
  Future<gtc.GtcSchedule> fetchSchedule(String classCode) async =>
      throw StateError('No fake schedule was configured.');
}

final class _FakeGtc implements gtc.GtcScheduleClient {
  List<gtc.GtcClass> classes = const [];
  gtc.GtcSchedule? schedule;
  Object? error;
  Completer<void>? gate;
  final Completer<void> started = Completer<void>();

  @override
  Future<List<gtc.GtcClass>> fetchClasses() async => classes;

  @override
  Future<gtc.GtcSchedule> fetchSchedule(String classCode) async {
    if (!started.isCompleted) started.complete();
    final currentGate = gate;
    if (currentGate != null) await currentGate.future;
    final currentError = error;
    if (currentError != null) throw currentError;
    final currentSchedule = schedule;
    if (currentSchedule == null) {
      throw StateError('No fake schedule was configured.');
    }
    return currentSchedule;
  }
}

gtc.GtcSchedule _schedule(
  String classCode, {
  List<gtc.GtcScheduleItem>? items,
  bool isValid = true,
  String? validationError,
}) => gtc.GtcSchedule(
  classCode: classCode,
  items: items ?? <gtc.GtcScheduleItem>[_item()],
  isValid: isValid,
  validationError: validationError,
);

gtc.GtcScheduleItem _item({
  DateTime? date,
  String title = 'Exam',
  String? teacher = 'Ada Lovelace',
  DateTime? registration,
  String id = 'activity-1',
}) => gtc.GtcScheduleItem(
  date: date ?? DateTime(2026, 9, 3),
  activity: gtc.GtcActivity(
    id: id,
    title: title,
    type: gtc.GtcActivityType.exam,
    teacher: teacher,
    registrationTimestamp: registration ?? DateTime(2026, 8, 18, 10, 15),
  ),
);

Future<List<Map<String, Object?>>> _calendarItems(
  DatabaseService database,
) async => database.db.query('calendarItems', orderBy: 'start ASC, name ASC');

Future<List<Map<String, Object?>>> _provenanceRows(
  DatabaseService database,
) async => database.db.query('calendarItemSources', orderBy: 'upstreamId ASC');

Future<void> _updateCalendarItem(
  DatabaseService database, {
  required String name,
  required String description,
}) async {
  final rows = await _calendarItems(database);
  await database.db.update(
    'calendarItems',
    <String, Object?>{'name': name, 'description': description},
    where: 'id = ?',
    whereArgs: <Object?>[rows.single['id']],
  );
}

Future<void> _updateCalendarItemTime(
  DatabaseService database, {
  required DateTime start,
  required DateTime end,
}) async {
  final rows = await _calendarItems(database);
  await database.db.update(
    'calendarItems',
    <String, Object?>{
      'start': start.millisecondsSinceEpoch ~/ 1000,
      'end': end.millisecondsSinceEpoch ~/ 1000,
    },
    where: 'id = ?',
    whereArgs: <Object?>[rows.single['id']],
  );
}
