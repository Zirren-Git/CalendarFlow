import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flow_api/helpers/setup.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flow_api/models/event/model.dart';
import 'package:flow_api/services/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setupAPI();
  sqfliteFfiInit();

  test('version 4 recurrence aliases migrate without data loss', () async {
    final tempDirectory = await Directory.systemTemp.createTemp(
      'flow-migration-test-',
    );
    final databasePath = '${tempDirectory.path}/flow.db';
    final id = Uint8List.fromList(List<int>.generate(16, (index) => index));
    DatabaseService? service;

    try {
      final oldDatabase = await databaseFactoryFfi.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 4,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE events (
                id BLOB(16) PRIMARY KEY,
                parentId BLOB(16),
                blocked INTEGER NOT NULL DEFAULT 1,
                name VARCHAR(100) NOT NULL DEFAULT '',
                description TEXT NOT NULL DEFAULT '',
                location TEXT NOT NULL DEFAULT '',
                extra TEXT
              )
            ''');
            await db.execute('''
              CREATE TABLE calendarItems (
                runtimeType VARCHAR(32) NOT NULL DEFAULT 'FixedCalendarItem',
                id BLOB(16) PRIMARY KEY,
                name VARCHAR(100) NOT NULL DEFAULT '',
                description TEXT NOT NULL DEFAULT '',
                location VARCHAR(100) NOT NULL DEFAULT '',
                eventId BLOB(16),
                start INTEGER,
                end INTEGER,
                status VARCHAR(20) NOT NULL DEFAULT 'confirmed',
                repeatType VARCHAR(20) NOT NULL DEFAULT 'daily',
                interval INTEGER NOT NULL DEFAULT 1,
                variation INTEGER NOT NULL DEFAULT 0,
                count INTEGER NOT NULL DEFAULT 0,
                until INTEGER,
                exceptions TEXT
              )
            ''');
          },
        ),
      );
      await oldDatabase.insert('calendarItems', {
        'runtimeType': 'auto',
        'id': id,
        'name': 'Legacy recurrence',
        'start': DateTime(2026, 7, 20, 9).millisecondsSinceEpoch ~/ 1000,
        'end': DateTime(2026, 7, 20, 10).millisecondsSinceEpoch ~/ 1000,
        'repeatType': 'weekly',
        'interval': 2,
        'variation': RepeatingCalendarItem.encodeWeeklyWeekdays([
          DateTime.monday,
        ]),
        'count': 3,
      });
      await oldDatabase.close();

      Future<Database> openMigratedDatabase({
        String name = '',
        int? version,
        FutureOr<void> Function(Database, int, int)? onUpgrade,
        FutureOr<void> Function(Database, int)? onCreate,
      }) => databaseFactoryFfi.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: version,
          onUpgrade: onUpgrade,
          onCreate: onCreate,
          singleInstance: false,
        ),
      );

      service = DatabaseService(openMigratedDatabase);
      await service.setup('flow');

      expect(await service.getVersion(), databaseVersion);
      final migrated = await service.calendarItem.getCalendarItem(id);
      expect(migrated, isA<RepeatingCalendarItem>());
      final recurrence = migrated! as RepeatingCalendarItem;
      expect(recurrence.name, 'Legacy recurrence');
      expect(recurrence.repeatType, RepeatType.weekly);
      expect(recurrence.interval, 2);
      expect(recurrence.count, 3);
      expect(recurrence.weeklyWeekdays, [DateTime.monday]);

      final tables = await service.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final tableNames = tables.map((row) => row['name']).toSet();
      expect(tableNames, contains('calendarItemSources'));
      expect(tableNames, contains('sourceSyncStates'));
    } finally {
      await service?.db.close();
      await tempDirectory.delete(recursive: true);
    }
  });

  test(
    'version 8 tags events that were imported before categories existed',
    () async {
      final tempDirectory = await Directory.systemTemp.createTemp(
        'flow-category-',
      );
      DatabaseService? service;
      try {
        final databasePath = '${tempDirectory.path}/flow.db';
        // Build a database that looks like a release that already stored
        // imported events but had no category column.
        final legacy = await databaseFactoryFfi.openDatabase(
          databasePath,
          options: OpenDatabaseOptions(
            version: 4,
            onCreate: (db, version) async {
              await db.execute('''
              CREATE TABLE events (
                id BLOB(16) PRIMARY KEY,
                parentId BLOB(16),
                blocked INTEGER NOT NULL DEFAULT 1,
                name VARCHAR(100) NOT NULL DEFAULT '',
                description TEXT NOT NULL DEFAULT '',
                location VARCHAR(100) NOT NULL DEFAULT '',
                extra TEXT
              )
            ''');
              await db.execute('''
              CREATE TABLE calendarItems (
                runtimeType VARCHAR(32) NOT NULL DEFAULT 'FixedCalendarItem',
                id BLOB(16) PRIMARY KEY,
                name VARCHAR(100) NOT NULL DEFAULT '',
                description TEXT NOT NULL DEFAULT '',
                location VARCHAR(100) NOT NULL DEFAULT '',
                eventId BLOB(16),
                start INTEGER,
                end INTEGER,
                status VARCHAR(20) NOT NULL DEFAULT 'confirmed',
                repeatType VARCHAR(20) NOT NULL DEFAULT 'daily',
                interval INTEGER NOT NULL DEFAULT 1,
                variation INTEGER NOT NULL DEFAULT 0,
                count INTEGER NOT NULL DEFAULT 0,
                until INTEGER,
                exceptions TEXT
              )
            ''');
              await db.execute('''
              CREATE TABLE calendarItemSources (
                itemId BLOB(16) NOT NULL PRIMARY KEY,
                source TEXT NOT NULL,
                scope TEXT NOT NULL,
                upstreamId TEXT NOT NULL,
                snapshot TEXT
              )
            ''');
              final gtcId = createUniqueUint8List();
              final skolaId = createUniqueUint8List();
              final localId = createUniqueUint8List();
              await db.insert('calendarItems', <String, Object?>{
                'runtimeType': 'FixedCalendarItem',
                'id': gtcId,
                'name': 'Imported exam',
                'status': 'confirmed',
                'repeatType': 'daily',
                'interval': 1,
                'variation': 0,
                'count': 0,
              });
              await db.insert('calendarItems', <String, Object?>{
                'runtimeType': 'FixedCalendarItem',
                'id': skolaId,
                'name': 'Imported lesson',
                'status': 'confirmed',
                'repeatType': 'daily',
                'interval': 1,
                'variation': 0,
                'count': 0,
              });
              await db.insert('calendarItems', <String, Object?>{
                'runtimeType': 'FixedCalendarItem',
                'id': localId,
                'name': 'My own event',
                'status': 'confirmed',
                'repeatType': 'daily',
                'interval': 1,
                'variation': 0,
                'count': 0,
              });
              await db.insert('calendarItemSources', <String, Object?>{
                'itemId': gtcId,
                'source': 'gtc',
                'scope': 'T1b',
                'upstreamId': 'a1',
              });
              await db.insert('calendarItemSources', <String, Object?>{
                'itemId': skolaId,
                'source': 'skola24',
                'scope': 'T1cs',
                'upstreamId': 'l1',
              });
            },
          ),
        );
        await legacy.close();

        service = DatabaseService(
          ({
            String name = '',
            int? version,
            FutureOr<void> Function(Database, int, int)? onUpgrade,
            FutureOr<void> Function(Database, int)? onCreate,
          }) => databaseFactoryFfi.openDatabase(
            databasePath,
            options: OpenDatabaseOptions(
              version: version,
              onCreate: onCreate,
              onUpgrade: onUpgrade,
              singleInstance: false,
            ),
          ),
        );
        await service.setup('test');

        final rows = await service.db.query(
          'calendarItems',
          orderBy: 'name ASC',
        );
        expect(rows.map((row) => '${row['name']}: ${row['category']}'), [
          'Imported exam: ${CalendarItemCategory.exam.name}',
          'Imported lesson: ${CalendarItemCategory.lesson.name}',
          'My own event: ${CalendarItemCategory.none.name}',
        ]);
      } finally {
        await service?.db.close();
        await tempDirectory.delete(recursive: true);
      }
    },
  );
}
