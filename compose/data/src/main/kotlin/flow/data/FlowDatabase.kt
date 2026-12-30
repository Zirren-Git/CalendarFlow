package flow.data

import java.sql.Connection
import java.sql.DriverManager

/**
 * Opens the Flow database and keeps it at the current schema version.
 *
 * The port mirrors the Dart `DatabaseService`: foreign keys are enforced per
 * connection, a database with no tables is created at the current schema, and
 * an older database runs the same migration chain the Dart app runs. The SQL
 * in [migrate] is a 1:1 port of `api/lib/services/migration.dart`.
 */
class FlowDatabase private constructor(val connection: Connection) : AutoCloseable {

    companion object {
        /**
         * Opens (and if needed creates or upgrades) the database at [path].
         */
        fun open(path: String): FlowDatabase {
            val connection = DriverManager.getConnection("jdbc:sqlite:$path")
            // Foreign keys are per connection in SQLite, so this runs on open,
            // exactly like the Dart setup.
            execute(connection, "PRAGMA foreign_keys = ON")
            val db = FlowDatabase(connection)
            if (!db.hasTables()) {
                db.createAll()
            } else if (db.userVersion() < Schema.version) {
                db.migrate(db.userVersion(), Schema.version)
            }
            db.setVersion(Schema.version)
            return db
        }
    }

    /** The schema version stored in the file. */
    fun userVersion(): Int = queryInt(connection, "PRAGMA user_version")

    private fun setVersion(version: Int) {
        execute(connection, "PRAGMA user_version = $version")
    }

    /** Whether the file already holds any of the app's tables. */
    fun hasTables(): Boolean {
        val sql = "SELECT COUNT(*) FROM sqlite_master " +
            "WHERE type = 'table' AND name NOT LIKE 'sqlite_%'"
        return queryInt(connection, sql) > 0
    }

    /** Creates every table of the current schema. Safe on an existing database. */
    fun createAll() {
        for (statement in Schema.coreTables) execute(connection, statement)
        for (connector in Schema.connectors) {
            execute(connection, Schema.connectorCreate(connector))
        }
    }

    /** Table names currently present, sorted. Diagnostic and test helper. */
    fun tableNames(): List<String> {
        val sql = "SELECT name FROM sqlite_master WHERE type = 'table' " +
            "AND name NOT LIKE 'sqlite_%' ORDER BY name"
        val names = mutableListOf<String>()
        connection.prepareStatement(sql).use { statement ->
            statement.executeQuery().use { rows ->
                while (rows.next()) names.add(rows.getString(1))
            }
        }
        return names
    }

    override fun close() {
        connection.close()
    }

    /**
     * The migration chain, ported 1:1 from `api/lib/services/migration.dart`.
     * Old databases carry their own old schemas; the chain only ever rebuilds
     * a table from the current definitions, which is why this needs no
     * historical schema files.
     */
    fun migrate(oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            execute(connection, coreCreate("labels"))
            execute(
                connection,
                Schema.connectorCreate(connector("labelNotes")),
            )
        }
        if (oldVersion < 3) {
            execute(connection, "ALTER TABLE notes ADD notebookId BLOB(16)")
            execute(connection, coreCreate("notebooks"))
            inTransaction {
                execute(connection, "ALTER TABLE calendarItems ADD groupId BLOB(16)")
                execute(connection, "ALTER TABLE calendarItems ADD placeId BLOB(16)")
            }
        }
        if (oldVersion < 4) {
            // The connector tables arrive in the Dart creation order.
            for (name in listOf(
                "eventGroups", "eventUsers", "groupNotes", "userNotes",
                "calendaritemGroups", "calendarItemUsers", "userResources",
                "groupResources", "eventResources", "calendarItemResources",
                "userGroups", "userNotebooks", "groupNotebooks",
                "userLabels", "groupLabels",
            )) {
                execute(connection, Schema.connectorCreate(connector(name)))
            }
            execute(connection, "ALTER TABLE places RENAME TO resources")
            execute(connection, "PRAGMA foreign_keys=off")

            // Rebuild events from the current schema, moving the old direct
            // links into the new connector tables.
            inTransaction {
                execute(connection, renamedCreate("events", "events_temp"))
                execute(
                    connection,
                    "INSERT INTO events_temp SELECT id, parentId, blocked, name, " +
                        "description, location, extra FROM events",
                )
                execute(
                    connection,
                    "INSERT INTO eventResources(eventId, resourceId) " +
                        "SELECT id, placeId FROM events WHERE placeId IS NOT NULL",
                )
                execute(
                    connection,
                    "INSERT INTO eventGroups(eventId, groupId) " +
                        "SELECT id, groupId FROM events WHERE groupId IS NOT NULL",
                )
                execute(connection, "DROP TABLE events")
                execute(connection, "ALTER TABLE events_temp RENAME TO events")
            }

            // Rebuild calendarItems the same way.
            inTransaction {
                execute(connection, renamedCreate("calendarItems", "calendarItems_temp"))
                execute(
                    connection,
                    "INSERT INTO calendarItems_temp (" +
                        "runtimeType, id, name, description, location, eventId, start, end, " +
                        "status, repeatType, interval, variation, count, until, exceptions) " +
                        "SELECT runtimeType, id, name, description, location, eventId, start, end, " +
                        "status, repeatType, interval, variation, count, until, exceptions " +
                        "FROM calendarItems",
                )
                execute(
                    connection,
                    "INSERT INTO calendarItemResources(itemId, resourceId) " +
                        "SELECT id, placeId FROM calendarItems WHERE placeId IS NOT NULL",
                )
                execute(
                    connection,
                    "INSERT INTO calendarItemGroups(itemId, groupId) " +
                        "SELECT id, groupId FROM calendarItems WHERE groupId IS NOT NULL",
                )
                execute(connection, "DROP TABLE calendarItems")
                execute(connection, "ALTER TABLE calendarItems_temp RENAME TO calendarItems")
            }

            // Rebuild users the same way.
            inTransaction {
                execute(connection, renamedCreate("users", "users_temp"))
                execute(
                    connection,
                    "INSERT INTO users_temp " +
                        "SELECT id, name, email, description, phone, image FROM users",
                )
                execute(
                    connection,
                    "INSERT INTO userGroups(userId, groupId) " +
                        "SELECT id, groupId FROM users WHERE groupId IS NOT NULL",
                )
                execute(connection, "DROP TABLE users")
                execute(connection, "ALTER TABLE users_temp RENAME TO users")
            }
            execute(connection, "PRAGMA foreign_keys=on")
        }
        if (oldVersion < 5) {
            // The runtime type is normalised to the two values the app knows;
            // retired names map onto the shape they were.
            execute(connection, "PRAGMA foreign_keys=off")
            inTransaction {
                execute(connection, renamedCreate("calendarItems", "calendarItems_temp_v5"))
                // The columns are listed so that a column the current schema added,
                // such as the category and the colour, keeps its default instead of
                // failing the rebuild. The category migration for version 7 sets those
                // two columns afterwards.
                execute(
                    connection,
                    "INSERT INTO calendarItems_temp_v5 " +
                        "(runtimeType, id, name, description, location, eventId, start, end, " +
                        "status, repeatType, interval, variation, count, until, exceptions) " +
                        "SELECT " +
                        "CASE " +
                        "WHEN runtimeType IN ('RepeatingCalendarItem', 'repeating', 'AutoCalendarItem', 'auto') THEN 'RepeatingCalendarItem' " +
                        "ELSE 'FixedCalendarItem' " +
                        "END, " +
                        "id, name, description, location, eventId, start, end, " +
                        "status, repeatType, interval, variation, count, until, exceptions " +
                        "FROM calendarItems",
                )
                execute(connection, "DROP TABLE calendarItems")
                execute(connection, "ALTER TABLE calendarItems_temp_v5 RENAME TO calendarItems")
            }
            execute(connection, "PRAGMA foreign_keys=on")
        }

        // Database version 6: provenance and scheduler state for imported items.
        if (oldVersion < 6) {
            execute(connection, coreCreate("calendarItemSources"))
            execute(connection, coreCreate("sourceSyncStates"))
        }

        // Database version 7: categories and colours for calendar items. The
        // version 5 rebuild already creates the new columns, because it
        // recreates the table from the current schema, so the columns are
        // added only when they are missing.
        if (oldVersion < 7) {
            addColumnIfMissing("calendarItems", "category", "VARCHAR(20)")
            addColumnIfMissing("calendarItems", "color", "VARCHAR(9)")
            execute(connection, "UPDATE calendarItems SET category = 'none' WHERE category IS NULL")
        }

        // Database version 8: categories for events that were already imported.
        // The source of an imported event is recorded in its provenance row,
        // which says exactly which import installed it, so the category can be
        // recovered without a re-sync.
        if (oldVersion < 8) {
            addColumnIfMissing("calendarItems", "category", "VARCHAR(20)")
            execute(
                connection,
                "UPDATE calendarItems SET category = 'exam' " +
                    "WHERE category = 'none' AND EXISTS (" +
                    "  SELECT 1 FROM calendarItemSources " +
                    "  WHERE calendarItemSources.itemId = calendarItems.id " +
                    "    AND calendarItemSources.source = 'gtc')",
            )
            execute(
                connection,
                "UPDATE calendarItems SET category = 'lesson' " +
                    "WHERE category = 'none' AND EXISTS (" +
                    "  SELECT 1 FROM calendarItemSources " +
                    "  WHERE calendarItemSources.itemId = calendarItems.id " +
                    "    AND calendarItemSources.source = 'skola24')",
            )
        }
    }

    private fun connector(table: String) =
        Schema.connectors.first { it.table == table }

    /** The current-schema CREATE template for one core table. */
    private fun coreCreate(table: String): String {
        val needle = "CREATE TABLE IF NOT EXISTS $table ("
        return Schema.coreTables.first { it.contains(needle) }
    }

    /** The same template, creating the table under a different name. */
    private fun renamedCreate(table: String, newName: String): String =
        coreCreate(table).replaceFirst(
            Regex("CREATE TABLE IF NOT EXISTS \\w+"),
            "CREATE TABLE IF NOT EXISTS $newName",
        )

    private fun addColumnIfMissing(table: String, column: String, type: String) {
        if (column in tableColumns(table)) return
        execute(connection, "ALTER TABLE $table ADD $column $type")
    }

    /** The columns a table currently has. */
    private fun tableColumns(table: String): Set<String> {
        val columns = mutableSetOf<String>()
        connection.prepareStatement("PRAGMA table_info($table)").use { statement ->
            statement.executeQuery().use { rows ->
                while (rows.next()) columns.add(rows.getString("name"))
            }
        }
        return columns
    }

    /** Runs [block] in one transaction, rolling back on any failure. */
    private fun inTransaction(block: () -> Unit) {
        val previous = connection.autoCommit
        connection.autoCommit = false
        try {
            block()
            connection.commit()
        } catch (error: Exception) {
            connection.rollback()
            throw error
        } finally {
            connection.autoCommit = previous
        }
    }
}

private fun execute(connection: Connection, sql: String) {
    val statement = connection.createStatement()
    try {
        statement.execute(sql)
    } finally {
        statement.close()
    }
}

private fun queryInt(connection: Connection, sql: String): Int {
    val statement = connection.createStatement()
    try {
        val rows = statement.executeQuery(sql)
        try {
            return if (rows.next()) rows.getInt(1) else 0
        } finally {
            rows.close()
        }
    } finally {
        statement.close()
    }
}
