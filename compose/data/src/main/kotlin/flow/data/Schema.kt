package flow.data

/**
 * The SQLite schema at database version 8, ported 1:1 from the Dart
 * `flow_api` package. Table names, column names, defaults and foreign keys
 * match the Dart definitions exactly, so a database written by either app
 * reads the same.
 *
 * Presentation-free and UI-free on purpose: this file owns the schema only.
 */
object Schema {
    /** The database version this code writes. Mirrors `databaseVersion` in Dart. */
    const val version = 8

    /**
     * One link table between two record tables, built from the Dart
     * `DatabaseModelConnector` template.
     */
    data class Connector(
        val table: String,
        val itemColumn: String,
        val connectedColumn: String,
        val connectedTable: String,
        val itemTable: String,
        val permission: Boolean = false,
    )

    /** The CREATE statement for one connector, matching the Dart template. */
    fun connectorCreate(c: Connector): String = """
        CREATE TABLE IF NOT EXISTS ${c.table} (
          ${c.itemColumn} BLOB(16) NOT NULL,
          ${c.connectedColumn} BLOB(16) NOT NULL,
          ${if (c.permission) "permission INTEGER NOT NULL DEFAULT 0," else ""}
          PRIMARY KEY (${c.connectedColumn}, ${c.itemColumn}),
          FOREIGN KEY (${c.connectedColumn}) REFERENCES ${c.connectedTable}(id) ON DELETE CASCADE,
          FOREIGN KEY (${c.itemColumn}) REFERENCES ${c.itemTable}(id) ON DELETE CASCADE
        )
    """.trimIndent()

    /** The core record tables plus the two provenance tables. */
    val coreTables: List<String> = listOf(
        """
        CREATE TABLE IF NOT EXISTS events (
          id BLOB(16) PRIMARY KEY,
          parentId BLOB(16),
          blocked INTEGER NOT NULL DEFAULT 1,
          name VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT NOT NULL DEFAULT '',
          location TEXT NOT NULL DEFAULT '',
          extra TEXT,
          FOREIGN KEY (parentId) REFERENCES events(id) ON DELETE CASCADE
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS calendarItems (
          runtimeType VARCHAR(32) NOT NULL DEFAULT 'FixedCalendarItem',
          id BLOB(16) PRIMARY KEY,
          name VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT NOT NULL DEFAULT '',
          location VARCHAR(100) NOT NULL DEFAULT '',
          eventId BLOB(16),
          start INTEGER,
          end INTEGER,
          status VARCHAR(20) NOT NULL DEFAULT 'confirmed',
          category VARCHAR(20) NOT NULL DEFAULT 'none',
          color VARCHAR(9),
          repeatType VARCHAR(20) NOT NULL DEFAULT 'daily',
          interval INTEGER NOT NULL DEFAULT 1,
          variation INTEGER NOT NULL DEFAULT 0,
          count INTEGER NOT NULL DEFAULT 0,
          until INTEGER,
          exceptions TEXT,
          FOREIGN KEY (eventId) REFERENCES events(id) ON DELETE CASCADE
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS notebooks (
          id BLOB(16) PRIMARY KEY,
          name VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS notes (
          id BLOB(16) PRIMARY KEY,
          name VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT,
          status VARCHAR(20),
          priority INTEGER NOT NULL DEFAULT 0,
          notebookId BLOB(16),
          parentId BLOB(16)
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS groups (
          id BLOB(16) PRIMARY KEY,
          name VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT,
          parentId BLOB(16)
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS labels (
          id BLOB(16) PRIMARY KEY,
          name VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT,
          color INTEGER NOT NULL DEFAULT 0
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS resources (
          id BLOB(16) PRIMARY KEY,
          name VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT,
          address TEXT
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS users (
          id BLOB(16) PRIMARY KEY,
          name VARCHAR(100) NOT NULL DEFAULT '',
          email VARCHAR(100) NOT NULL DEFAULT '',
          description TEXT,
          phone VARCHAR(100) NOT NULL DEFAULT '',
          image BLOB
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS calendarItemSources (
          itemId BLOB(16) NOT NULL PRIMARY KEY,
          source TEXT NOT NULL,
          scope TEXT NOT NULL,
          upstreamId TEXT NOT NULL,
          snapshot TEXT,
          FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE,
          UNIQUE (source, scope, upstreamId)
        )
        """,
        """
        CREATE TABLE IF NOT EXISTS sourceSyncStates (
          source TEXT NOT NULL PRIMARY KEY,
          scope TEXT,
          lastAttempt INTEGER,
          lastSuccess INTEGER,
          retryCount INTEGER NOT NULL DEFAULT 0,
          nextRetry INTEGER,
          lastError TEXT
        )
        """,
    )

    /**
     * The eighteen link tables, with the exact names the Dart code uses,
     * including the lowercase "i" in `calendaritemGroups`. SQLite table names
     * are case-insensitive, but an exact match keeps the port honest.
     */
    val connectors: List<Connector> = listOf(
        Connector("eventGroups", "groupId", "eventId", "events", "groups", permission = true),
        Connector("eventUsers", "userId", "eventId", "events", "users", permission = true),
        Connector("calendaritemGroups", "groupId", "itemId", "calendarItems", "groups", permission = true),
        Connector("calendarItemUsers", "userId", "itemId", "calendarItems", "users", permission = true),
        Connector("groupLabels", "labelId", "groupId", "groups", "labels", permission = true),
        Connector("userLabels", "labelId", "userId", "users", "labels", permission = true),
        Connector("labelNotes", "noteId", "labelId", "labels", "notes"),
        Connector("eventNotes", "noteId", "eventId", "events", "notes"),
        Connector("calendarItemNotes", "noteId", "itemId", "calendarItems", "notes"),
        Connector("userNotes", "noteId", "userId", "users", "notes", permission = true),
        Connector("groupNotes", "noteId", "groupId", "groups", "notes", permission = true),
        Connector("groupNotebooks", "notebookId", "groupId", "groups", "notebooks", permission = true),
        Connector("userNotebooks", "notebookId", "userId", "users", "notebooks", permission = true),
        Connector("eventResources", "resourceId", "eventId", "events", "resources"),
        Connector("calendarItemResources", "resourceId", "itemId", "calendarItems", "resources"),
        Connector("userResources", "resourceId", "userId", "users", "resources", permission = true),
        Connector("groupResources", "resourceId", "groupId", "groups", "resources", permission = true),
        Connector("userGroups", "groupId", "userId", "users", "groups"),
    )

    /** Every table name the schema owns, for tests and diagnostics. */
    val allTableNames: List<String> =
        (listOf(
            "events", "calendarItems", "notebooks", "notes", "groups",
            "labels", "resources", "users", "calendarItemSources", "sourceSyncStates",
        ) + connectors.map { it.table }).sorted()
}
