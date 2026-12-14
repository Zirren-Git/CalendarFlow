import 'package:flow_api/services/database.dart';
import 'package:sqflite_common/sqlite_api.dart';

Future<void> migrateDatabase(
  DatabaseService service,
  Database db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion < 2) {
    await service.label.create(db);
    await service.labelNote.create(db);
  }
  if (oldVersion < 3) {
    await db.execute("ALTER TABLE notes ADD notebookId BLOB(16)");
    await service.note.createNotebookDatabase(db);
    await db.transaction((txn) async {
      await txn.execute("ALTER TABLE calendarItems ADD groupId BLOB(16)");
      await txn.execute("ALTER TABLE calendarItems ADD placeId BLOB(16)");
    });
  }
  if (oldVersion < 4) {
    await service.eventGroup.create(db);
    await service.eventUser.create(db);
    await service.groupNote.create(db);
    await service.userNote.create(db);
    await service.calendarItemGroup.create(db);
    await service.calendarItemUser.create(db);
    await service.userResource.create(db);
    await service.groupResource.create(db);
    await service.eventResource.create(db);
    await service.calendarItemResource.create(db);
    await service.userGroup.create(db);
    await service.userNotebook.create(db);
    await service.groupNotebook.create(db);
    await service.userLabel.create(db);
    await service.groupLabel.create(db);
    await db.execute("ALTER TABLE places RENAME TO resources");
    await db.execute("PRAGMA foreign_keys=off");

    // Migrate events
    await db.transaction((txn) async {
      await service.event.create(txn, 'events_temp');
      await txn.execute(
        "INSERT INTO events_temp SELECT id, parentId, blocked, name, description, location, extra FROM events",
      );
      await txn.execute(
        "INSERT INTO eventResources(eventId, resourceId) "
        "SELECT id, placeId FROM events WHERE placeId IS NOT NULL",
      );
      await txn.execute(
        "INSERT INTO eventGroups(eventId, groupId) "
        "SELECT id, groupId FROM events WHERE groupId IS NOT NULL",
      );
      await txn.execute("DROP TABLE events");
      await txn.execute("ALTER TABLE events_temp RENAME TO events");
    });

    // Migrate calendarItems
    await db.transaction((txn) async {
      await service.calendarItem.create(txn, 'calendarItems_temp');
      await txn.execute(
        "INSERT INTO calendarItems_temp ("
        "runtimeType, id, name, description, location, eventId, start, end, "
        "status, repeatType, interval, variation, count, until, exceptions"
        ") "
        "SELECT runtimeType, id, name, description, location, eventId, start, end, "
        "status, repeatType, interval, variation, count, until, exceptions "
        "FROM calendarItems",
      );
      await txn.execute(
        "INSERT INTO calendarItemResources(itemId, resourceId) "
        "SELECT id, placeId FROM calendarItems WHERE placeId IS NOT NULL",
      );
      await txn.execute(
        "INSERT INTO calendarItemGroups(itemId, groupId) "
        "SELECT id, groupId FROM calendarItems WHERE groupId IS NOT NULL",
      );
      await txn.execute("DROP TABLE calendarItems");
      await txn.execute(
        "ALTER TABLE calendarItems_temp RENAME TO calendarItems",
      );
    });

    // Migrate users
    await db.transaction((txn) async {
      await service.user.create(txn, 'users_temp');
      await txn.execute(
        "INSERT INTO users_temp "
        "SELECT id, name, email, description, phone, image FROM users",
      );
      await txn.execute(
        "INSERT INTO userGroups(userId, groupId) "
        "SELECT id, groupId FROM users WHERE groupId IS NOT NULL",
      );
      await txn.execute("DROP TABLE users");
      await txn.execute("ALTER TABLE users_temp RENAME TO users");
    });
    await db.execute("PRAGMA foreign_keys=on");
  }

  if (oldVersion < 5) {
    await db.execute("PRAGMA foreign_keys=off");
    await db.transaction((txn) async {
      await service.calendarItem.create(txn, 'calendarItems_temp_v5');
      // The columns are listed so that a column the current schema added,
      // such as the category and the colour, keeps its default instead of
      // failing the rebuild. The category migration for version 7 sets those
      // two columns afterwards.
      await txn.execute(
        "INSERT INTO calendarItems_temp_v5 "
        "(runtimeType, id, name, description, location, eventId, start, end, "
        "status, repeatType, interval, variation, count, until, exceptions) "
        "SELECT "
        "CASE "
        "WHEN runtimeType IN ('RepeatingCalendarItem', 'repeating', 'AutoCalendarItem', 'auto') THEN 'RepeatingCalendarItem' "
        "ELSE 'FixedCalendarItem' "
        "END, "
        "id, name, description, location, eventId, start, end, "
        "status, repeatType, interval, variation, count, until, exceptions "
        "FROM calendarItems",
      );
      await txn.execute("DROP TABLE calendarItems");
      await txn.execute(
        "ALTER TABLE calendarItems_temp_v5 RENAME TO calendarItems",
      );
    });
    await db.execute("PRAGMA foreign_keys=on");
  }

  // Database version 6: provenance and scheduler state for imported items.
  if (oldVersion < 6) {
    await service.calendarItemSource.create(db);
    await service.sourceSyncState.create(db);
  }

  // Database version 7: categories and colours for calendar items.
  //
  // The rebuild of version 5 already creates the new columns, because it
  // recreates the table from the current schema. The columns are therefore
  // added only when they are missing, so a database that took both paths
  // still upgrades.
  if (oldVersion < 7) {
    await addColumnIfMissing(db, 'calendarItems', 'category', 'VARCHAR(20)');
    await addColumnIfMissing(db, 'calendarItems', 'color', 'VARCHAR(9)');
    await db.execute(
      "UPDATE calendarItems SET category = 'none' WHERE category IS NULL",
    );
  }

  // Database version 8: categories for events that were already imported.
  //
  // The category column arrives after versions that already stored imported
  // events, so those events carried no category. The source of an imported
  // event is recorded in its provenance row, which says exactly which import
  // installed it, so the category can be recovered without a re-sync.
  if (oldVersion < 8) {
    await addColumnIfMissing(db, 'calendarItems', 'category', 'VARCHAR(20)');
    // An event that carries no category is either one the user added, or one
    // imported by a release that had no categories yet. Only the latter can be
    // recovered, and its import says which category it belongs to. The version
    // 7 backfill already wrote 'none', so rows holding that value are the ones
    // that need the source consulted.
    await db.execute(
      "UPDATE calendarItems SET category = 'exam' "
      "WHERE category = 'none' AND EXISTS ("
      "  SELECT 1 FROM calendarItemSources "
      "  WHERE calendarItemSources.itemId = calendarItems.id "
      "    AND calendarItemSources.source = 'gtc')",
    );
    await db.execute(
      "UPDATE calendarItems SET category = 'lesson' "
      "WHERE category = 'none' AND EXISTS ("
      "  SELECT 1 FROM calendarItemSources "
      "  WHERE calendarItemSources.itemId = calendarItems.id "
      "    AND calendarItemSources.source = 'skola24')",
    );
  }
}

/// The columns a table currently has.
Future<Set<String>> _tableColumns(Database db, String table) async {
  final rows = await db.rawQuery('PRAGMA table_info($table)');
  return <String>{
    for (final row in rows) if (row['name'] is String) row['name'] as String,
  };
}

/// Adds a column to a table when the table does not have it yet.
Future<void> addColumnIfMissing(
  Database db,
  String table,
  String column,
  String type,
) async {
  final columns = await _tableColumns(db, table);
  if (columns.contains(column)) return;
  await db.execute('ALTER TABLE $table ADD $column $type');
}
