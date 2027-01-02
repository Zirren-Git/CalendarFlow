//! SQLite storage for the Compose app, ported from the Dart schema in
//! `api/lib/models/*/database.dart`.
//!
//! The schema mirrors the Flutter app's tables so a future import of an old
//! database file stays possible. IDs are 16-byte blobs, like the Dart
//! `Uint8List(16)` keys.

use rusqlite::{params, Connection, OptionalExtension};
use std::path::Path;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

/// The schema version this build writes. Bump it and add a migration step
/// in `migrate` whenever the schema changes.
pub const SCHEMA_VERSION: i32 = 2;

pub type Result<T> = std::result::Result<T, Error>;

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("database error: {0}")]
    Sql(#[from] rusqlite::Error),
    #[error("unknown table: {0}")]
    UnknownTable(String),
}

/// Create the v1 schema. Column names and defaults follow the Dart schema
/// exactly, including the odd `calendaritemGroups` spelling from the Flutter
/// app, so old database files can be imported later.
const SCHEMA_V1: &str = r#"
CREATE TABLE IF NOT EXISTS settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS events (
  id BLOB(16) PRIMARY KEY,
  parentId BLOB(16),
  blocked INTEGER NOT NULL DEFAULT 1,
  name VARCHAR(100) NOT NULL DEFAULT '',
  description TEXT NOT NULL DEFAULT '',
  location TEXT NOT NULL DEFAULT '',
  extra TEXT,
  FOREIGN KEY (parentId) REFERENCES events(id) ON DELETE CASCADE
);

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
);

CREATE TABLE IF NOT EXISTS groups (
  id BLOB(16) PRIMARY KEY,
  name VARCHAR(100) NOT NULL DEFAULT '',
  description TEXT,
  parentId BLOB(16)
);

CREATE TABLE IF NOT EXISTS labels (
  id BLOB(16) PRIMARY KEY,
  name VARCHAR(100) NOT NULL DEFAULT '',
  description TEXT,
  color INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS notebooks (
  id BLOB(16) PRIMARY KEY,
  name VARCHAR(100) NOT NULL DEFAULT '',
  description TEXT,
  status VARCHAR(20),
  priority INTEGER NOT NULL DEFAULT 0,
  notebookId BLOB(16),
  parentId BLOB(16)
);

CREATE TABLE IF NOT EXISTS notes (
  id BLOB(16) PRIMARY KEY,
  name VARCHAR(100) NOT NULL DEFAULT '',
  description TEXT,
  status VARCHAR(20),
  priority INTEGER NOT NULL DEFAULT 0,
  notebookId BLOB(16),
  parentId BLOB(16)
);

CREATE TABLE IF NOT EXISTS resources (
  id BLOB(16) PRIMARY KEY,
  name VARCHAR(100) NOT NULL DEFAULT '',
  description TEXT,
  address TEXT
);

CREATE TABLE IF NOT EXISTS users (
  id BLOB(16) PRIMARY KEY,
  name VARCHAR(100) NOT NULL DEFAULT '',
  email VARCHAR(100) NOT NULL DEFAULT '',
  description TEXT,
  phone VARCHAR(100) NOT NULL DEFAULT '',
  image BLOB
);
CREATE TABLE IF NOT EXISTS eventGroups (
  eventId BLOB(16) NOT NULL,
  groupId BLOB(16) NOT NULL,
  permission INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (eventId, groupId),
  FOREIGN KEY (eventId) REFERENCES events(id) ON DELETE CASCADE,
  FOREIGN KEY (groupId) REFERENCES groups(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS eventUsers (
  eventId BLOB(16) NOT NULL,
  userId BLOB(16) NOT NULL,
  permission INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (eventId, userId),
  FOREIGN KEY (eventId) REFERENCES events(id) ON DELETE CASCADE,
  FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS calendaritemGroups (
  itemId BLOB(16) NOT NULL,
  groupId BLOB(16) NOT NULL,
  permission INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (itemId, groupId),
  FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE,
  FOREIGN KEY (groupId) REFERENCES groups(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS calendarItemUsers (
  itemId BLOB(16) NOT NULL,
  userId BLOB(16) NOT NULL,
  permission INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (itemId, userId),
  FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE,
  FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS groupLabels (
  groupId BLOB(16) NOT NULL,
  labelId BLOB(16) NOT NULL,
  PRIMARY KEY (groupId, labelId),
  FOREIGN KEY (groupId) REFERENCES groups(id) ON DELETE CASCADE,
  FOREIGN KEY (labelId) REFERENCES labels(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS userLabels (
  userId BLOB(16) NOT NULL,
  labelId BLOB(16) NOT NULL,
  PRIMARY KEY (userId, labelId),
  FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (labelId) REFERENCES labels(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS labelNotes (
  labelId BLOB(16) NOT NULL,
  noteId BLOB(16) NOT NULL,
  PRIMARY KEY (labelId, noteId),
  FOREIGN KEY (labelId) REFERENCES labels(id) ON DELETE CASCADE,
  FOREIGN KEY (noteId) REFERENCES notes(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS eventNotes (
  eventId BLOB(16) NOT NULL,
  noteId BLOB(16) NOT NULL,
  PRIMARY KEY (eventId, noteId),
  FOREIGN KEY (eventId) REFERENCES events(id) ON DELETE CASCADE,
  FOREIGN KEY (noteId) REFERENCES notes(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS calendarItemNotes (
  itemId BLOB(16) NOT NULL,
  noteId BLOB(16) NOT NULL,
  PRIMARY KEY (itemId, noteId),
  FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE,
  FOREIGN KEY (noteId) REFERENCES notes(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS userNotes (
  userId BLOB(16) NOT NULL,
  noteId BLOB(16) NOT NULL,
  PRIMARY KEY (userId, noteId),
  FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (noteId) REFERENCES notes(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS groupNotes (
  groupId BLOB(16) NOT NULL,
  noteId BLOB(16) NOT NULL,
  PRIMARY KEY (groupId, noteId),
  FOREIGN KEY (groupId) REFERENCES groups(id) ON DELETE CASCADE,
  FOREIGN KEY (noteId) REFERENCES notes(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS userNotebooks (
  userId BLOB(16) NOT NULL,
  notebookId BLOB(16) NOT NULL,
  PRIMARY KEY (userId, notebookId),
  FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (notebookId) REFERENCES notebooks(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS groupNotebooks (
  groupId BLOB(16) NOT NULL,
  notebookId BLOB(16) NOT NULL,
  PRIMARY KEY (groupId, notebookId),
  FOREIGN KEY (groupId) REFERENCES groups(id) ON DELETE CASCADE,
  FOREIGN KEY (notebookId) REFERENCES notebooks(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS eventResources (
  eventId BLOB(16) NOT NULL,
  resourceId BLOB(16) NOT NULL,
  PRIMARY KEY (eventId, resourceId),
  FOREIGN KEY (eventId) REFERENCES events(id) ON DELETE CASCADE,
  FOREIGN KEY (resourceId) REFERENCES resources(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS groupResources (
  groupId BLOB(16) NOT NULL,
  resourceId BLOB(16) NOT NULL,
  PRIMARY KEY (groupId, resourceId),
  FOREIGN KEY (groupId) REFERENCES groups(id) ON DELETE CASCADE,
  FOREIGN KEY (resourceId) REFERENCES resources(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS calendarItemResources (
  itemId BLOB(16) NOT NULL,
  resourceId BLOB(16) NOT NULL,
  PRIMARY KEY (itemId, resourceId),
  FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE,
  FOREIGN KEY (resourceId) REFERENCES resources(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS userResources (
  userId BLOB(16) NOT NULL,
  resourceId BLOB(16) NOT NULL,
  PRIMARY KEY (userId, resourceId),
  FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (resourceId) REFERENCES resources(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS userGroups (
  userId BLOB(16) NOT NULL,
  groupId BLOB(16) NOT NULL,
  PRIMARY KEY (userId, groupId),
  FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (groupId) REFERENCES groups(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS calendarItemSources (
  itemId BLOB(16) NOT NULL PRIMARY KEY,
  source TEXT NOT NULL,
  scope TEXT NOT NULL,
  upstreamId TEXT NOT NULL,
  snapshot TEXT,
  FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE,
  UNIQUE (source, scope, upstreamId)
);

CREATE TABLE IF NOT EXISTS sourceSyncStates (
  source TEXT NOT NULL PRIMARY KEY,
  scope TEXT,
  lastAttempt INTEGER,
  lastSuccess INTEGER,
  retryCount INTEGER NOT NULL DEFAULT 0,
  nextRetry INTEGER,
  lastError TEXT
);
"#;

/// The connector tables, whitelisted so the generic connect/disconnect
/// helpers can never receive an arbitrary table name.
const CONNECTOR_TABLES: &[(&str, &str, &str)] = &[
    ("eventGroups", "eventId", "groupId"),
    ("eventUsers", "eventId", "userId"),
    ("calendaritemGroups", "itemId", "groupId"),
    ("calendarItemUsers", "itemId", "userId"),
    ("groupLabels", "groupId", "labelId"),
    ("userLabels", "userId", "labelId"),
    ("labelNotes", "labelId", "noteId"),
    ("eventNotes", "eventId", "noteId"),
    ("calendarItemNotes", "itemId", "noteId"),
    ("userNotes", "userId", "noteId"),
    ("groupNotes", "groupId", "noteId"),
    ("userNotebooks", "userId", "notebookId"),
    ("groupNotebooks", "groupId", "notebookId"),
    ("eventResources", "eventId", "resourceId"),
    ("groupResources", "groupId", "resourceId"),
    ("calendarItemResources", "itemId", "resourceId"),
    ("userResources", "userId", "resourceId"),
    ("userGroups", "userId", "groupId"),
];

static ID_COUNTER: AtomicU64 = AtomicU64::new(0);

/// A fresh 16-byte id, unique within this process and across restarts.
///
/// The Dart app uses 16 random bytes; this uses a counter mixed into a
/// time-seeded xorshift, which is good enough for local row keys and needs
/// no extra dependency.
pub fn new_id() -> [u8; 16] {
    let mut state = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_nanos() as u64)
        .unwrap_or(1)
        ^ (std::process::id() as u64) << 32;
    let counter = ID_COUNTER.fetch_add(1, Ordering::Relaxed);
    state ^= counter.wrapping_mul(0x9E37_79B9_7F4A_7C15);
    // xorshift64*
    let mut bytes = [0u8; 16];
    for chunk in bytes.chunks_mut(8) {
        state ^= state >> 12;
        state ^= state << 25;
        state ^= state >> 27;
        let value = state.wrapping_mul(0x2545_F491_4F6C_DD1D);
        chunk.copy_from_slice(&value.to_le_bytes());
    }
    bytes
}

/// An open CalendarFlow database.
pub struct Db {
    conn: Connection,
}

impl Db {
    /// Open (and create if needed) the database at `path`.
    pub fn open(path: &Path) -> Result<Self> {
        let conn = Connection::open(path)?;
        let db = Self { conn };
        db.migrate()?;
        Ok(db)
    }

    /// An in-memory database, used by the tests.
    pub fn open_in_memory() -> Result<Self> {
        let conn = Connection::open_in_memory()?;
        let db = Self { conn };
        db.migrate()?;
        Ok(db)
    }

    fn migrate(&self) -> Result<()> {
        self.conn
            .pragma_update(None, "foreign_keys", "ON")
            .map_err(Error::Sql)?;
        let version: i32 = self
            .conn
            .pragma_query_value(None, "user_version", |row| row.get(0))
            .map_err(Error::Sql)?;
        if version < 1 {
            self.conn.execute_batch(SCHEMA_V1)?;
        }
        if version < 2 {
            // M4: reminders for exams and other items.
            self.conn.execute_batch(
                "CREATE TABLE IF NOT EXISTS alarms (
                   id BLOB(16) NOT NULL PRIMARY KEY,
                   itemId BLOB(16) NOT NULL,
                   alarmEpochMs INTEGER NOT NULL,
                   message TEXT NOT NULL DEFAULT '',
                   notified INTEGER NOT NULL DEFAULT 0,
                   FOREIGN KEY (itemId) REFERENCES calendarItems(id) ON DELETE CASCADE
                 );
                 CREATE INDEX IF NOT EXISTS idx_alarms_due ON alarms (alarmEpochMs, notified);",
            )?;
        }
        self.conn
            .pragma_update(None, "user_version", SCHEMA_VERSION)
            .map_err(Error::Sql)?;
        Ok(())
    }

    /// The underlying connection, for advanced queries.
    pub fn conn(&self) -> &Connection {
        &self.conn
    }
    // ---- settings ----

    pub fn get_setting(&self, key: &str) -> Result<Option<String>> {
        Ok(self
            .conn
            .query_row(
                "SELECT value FROM settings WHERE key = ?1",
                params![key],
                |row| row.get::<_, String>(0),
            )
            .optional()?)
    }

    pub fn set_setting(&self, key: &str, value: &str) -> Result<()> {
        self.conn.execute(
            "INSERT INTO settings (key, value) VALUES (?1, ?2)
             ON CONFLICT(key) DO UPDATE SET value = ?2",
            params![key, value],
        )?;
        Ok(())
    }

    // ---- events ----

    pub fn save_event(
        &self,
        id: &[u8],
        parent_id: Option<&[u8]>,
        blocked: bool,
        name: &str,
        description: &str,
        location: &str,
        extra: Option<&str>,
    ) -> Result<()> {
        self.conn.execute(
            "INSERT INTO events (id, parentId, blocked, name, description, location, extra)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
             ON CONFLICT(id) DO UPDATE SET
               parentId = ?2, blocked = ?3, name = ?4,
               description = ?5, location = ?6, extra = ?7",
            params![id, parent_id, blocked as i32, name, description, location, extra],
        )?;
        Ok(())
    }

    pub fn get_event(&self, id: &[u8]) -> Result<Option<EventRow>> {
        Ok(self
            .conn
            .query_row(
                "SELECT id, parentId, blocked, name, description, location, extra
                 FROM events WHERE id = ?1",
                params![id],
                EventRow::from_row,
            )
            .optional()?)
    }

    pub fn list_events(&self, search: &str, limit: i64, offset: i64) -> Result<Vec<EventRow>> {
        let mut stmt = self.conn.prepare(
            "SELECT id, parentId, blocked, name, description, location, extra
             FROM events WHERE name LIKE '%' || ?1 || '%'
             ORDER BY name LIMIT ?2 OFFSET ?3",
        )?;
        let rows = stmt
            .query_map(params![search, limit, offset], EventRow::from_row)?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn delete_event(&self, id: &[u8]) -> Result<bool> {
        Ok(self.conn.execute("DELETE FROM events WHERE id = ?1", params![id])? == 1)
    }

    // ---- calendar items ----

    pub fn save_calendar_item(&self, item: &CalendarItemRow) -> Result<()> {
        self.conn.execute(
            "INSERT INTO calendarItems
               (runtimeType, id, name, description, location, eventId, start, end,
                status, category, color, repeatType, interval, variation, count, until, exceptions)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16, ?17)
             ON CONFLICT(id) DO UPDATE SET
               runtimeType = ?1, name = ?3, description = ?4, location = ?5,
               eventId = ?6, start = ?7, end = ?8, status = ?9, category = ?10,
               color = ?11, repeatType = ?12, interval = ?13, variation = ?14,
               count = ?15, until = ?16, exceptions = ?17",
            params![
                item.runtime_type, item.id, item.name, item.description, item.location,
                item.event_id, item.start, item.end, item.status, item.category, item.color,
                item.repeat_type, item.interval, item.variation, item.count, item.until,
                item.exceptions
            ],
        )?;
        Ok(())
    }

    pub fn get_calendar_item(&self, id: &[u8]) -> Result<Option<CalendarItemRow>> {
        Ok(self
            .conn
            .query_row(
                "SELECT runtimeType, id, name, description, location, eventId, start, end,
                        status, category, color, repeatType, interval, variation, count, until, exceptions
                 FROM calendarItems WHERE id = ?1",
                params![id],
                CalendarItemRow::from_row,
            )
            .optional()?)
    }

    /// Calendar items that overlap `[start_ms, end_ms)`, fixed items only.
    /// Repeating items are expanded by the caller for now (M3).
    pub fn list_calendar_items_between(
        &self,
        start_ms: i64,
        end_ms: i64,
        limit: i64,
        offset: i64,
    ) -> Result<Vec<CalendarItemRow>> {
        let mut stmt = self.conn.prepare(
            "SELECT runtimeType, id, name, description, location, eventId, start, end,
                    status, category, color, repeatType, interval, variation, count, until, exceptions
             FROM calendarItems
             WHERE runtimeType != 'RepeatingCalendarItem'
               AND (start IS NOT NULL OR end IS NOT NULL)
               AND ((end IS NULL OR end > ?1) AND (start IS NULL OR start < ?2)
                    OR (start = end AND start >= ?1 AND start < ?2))
             ORDER BY start
             LIMIT ?3 OFFSET ?4",
        )?;
        let rows = stmt
            .query_map(params![start_ms, end_ms, limit, offset], CalendarItemRow::from_row)?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn delete_calendar_item(&self, id: &[u8]) -> Result<bool> {
        Ok(self
            .conn
            .execute("DELETE FROM calendarItems WHERE id = ?1", params![id])?
            == 1)
    }
    // ---- groups / labels / notes / resources / users ----

    pub fn save_group(&self, id: &[u8], name: &str, description: Option<&str>, parent_id: Option<&[u8]>) -> Result<()> {
        self.conn.execute(
            "INSERT INTO groups (id, name, description, parentId) VALUES (?1, ?2, ?3, ?4)
             ON CONFLICT(id) DO UPDATE SET name = ?2, description = ?3, parentId = ?4",
            params![id, name, description, parent_id],
        )?;
        Ok(())
    }

    pub fn list_groups(&self) -> Result<Vec<(Vec<u8>, String)>> {
        let mut stmt = self.conn.prepare("SELECT id, name FROM groups ORDER BY name")?;
        let rows = stmt
            .query_map([], |row| Ok((row.get::<_, Vec<u8>>(0)?, row.get::<_, String>(1)?)))?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn delete_group(&self, id: &[u8]) -> Result<bool> {
        Ok(self.conn.execute("DELETE FROM groups WHERE id = ?1", params![id])? == 1)
    }

    pub fn save_label(&self, id: &[u8], name: &str, description: Option<&str>, color: i32) -> Result<()> {
        self.conn.execute(
            "INSERT INTO labels (id, name, description, color) VALUES (?1, ?2, ?3, ?4)
             ON CONFLICT(id) DO UPDATE SET name = ?2, description = ?3, color = ?4",
            params![id, name, description, color],
        )?;
        Ok(())
    }

    pub fn list_labels(&self) -> Result<Vec<(Vec<u8>, String, i32)>> {
        let mut stmt = self.conn.prepare("SELECT id, name, color FROM labels ORDER BY name")?;
        let rows = stmt
            .query_map([], |row| {
                Ok((
                    row.get::<_, Vec<u8>>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, i32>(2)?,
                ))
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn delete_label(&self, id: &[u8]) -> Result<bool> {
        Ok(self.conn.execute("DELETE FROM labels WHERE id = ?1", params![id])? == 1)
    }

    pub fn save_note(
        &self,
        id: &[u8],
        name: &str,
        description: Option<&str>,
        status: Option<&str>,
        priority: i32,
        notebook_id: Option<&[u8]>,
        parent_id: Option<&[u8]>,
    ) -> Result<()> {
        self.conn.execute(
            "INSERT INTO notes (id, name, description, status, priority, notebookId, parentId)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
             ON CONFLICT(id) DO UPDATE SET
               name = ?2, description = ?3, status = ?4, priority = ?5,
               notebookId = ?6, parentId = ?7",
            params![id, name, description, status, priority, notebook_id, parent_id],
        )?;
        Ok(())
    }

    pub fn list_notes(&self) -> Result<Vec<(Vec<u8>, String, Option<String>)>> {
        let mut stmt = self.conn.prepare("SELECT id, name, description FROM notes ORDER BY name")?;
        let rows = stmt
            .query_map([], |row| {
                Ok((
                    row.get::<_, Vec<u8>>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, Option<String>>(2)?,
                ))
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn delete_note(&self, id: &[u8]) -> Result<bool> {
        Ok(self.conn.execute("DELETE FROM notes WHERE id = ?1", params![id])? == 1)
    }

    pub fn save_resource(&self, id: &[u8], name: &str, description: Option<&str>, address: Option<&str>) -> Result<()> {
        self.conn.execute(
            "INSERT INTO resources (id, name, description, address) VALUES (?1, ?2, ?3, ?4)
             ON CONFLICT(id) DO UPDATE SET name = ?2, description = ?3, address = ?4",
            params![id, name, description, address],
        )?;
        Ok(())
    }

    pub fn list_resources(&self) -> Result<Vec<(Vec<u8>, String)>> {
        let mut stmt = self.conn.prepare("SELECT id, name FROM resources ORDER BY name")?;
        let rows = stmt
            .query_map([], |row| Ok((row.get::<_, Vec<u8>>(0)?, row.get::<_, String>(1)?)))?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn delete_resource(&self, id: &[u8]) -> Result<bool> {
        Ok(self.conn.execute("DELETE FROM resources WHERE id = ?1", params![id])? == 1)
    }

    pub fn save_user(
        &self,
        id: &[u8],
        name: &str,
        email: &str,
        description: Option<&str>,
        phone: &str,
    ) -> Result<()> {
        self.conn.execute(
            "INSERT INTO users (id, name, email, description, phone) VALUES (?1, ?2, ?3, ?4, ?5)
             ON CONFLICT(id) DO UPDATE SET name = ?2, email = ?3, description = ?4, phone = ?5",
            params![id, name, email, description, phone],
        )?;
        Ok(())
    }

    pub fn list_users(&self) -> Result<Vec<(Vec<u8>, String)>> {
        let mut stmt = self.conn.prepare("SELECT id, name FROM users ORDER BY name")?;
        let rows = stmt
            .query_map([], |row| Ok((row.get::<_, Vec<u8>>(0)?, row.get::<_, String>(1)?)))?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn delete_user(&self, id: &[u8]) -> Result<bool> {
        Ok(self.conn.execute("DELETE FROM users WHERE id = ?1", params![id])? == 1)
    }

    // ---- connectors ----

    fn connector_columns(table: &str) -> Result<(&'static str, &'static str, &'static str)> {
        CONNECTOR_TABLES
            .iter()
            .find(|(name, _, _)| *name == table)
            .map(|(name, connected, item)| (*name, *connected, *item))
            .ok_or_else(|| Error::UnknownTable(table.to_string()))
    }

    /// Link two rows in a connector table. `connected` and `item` are the
    /// two 16-byte ids, in the order the table names them.
    pub fn connect(&self, table: &str, connected: &[u8], item: &[u8]) -> Result<()> {
        let (table, connected_col, item_col) = Self::connector_columns(table)?;
        let sql = format!(
            "INSERT OR IGNORE INTO {table} ({connected_col}, {item_col}) VALUES (?1, ?2)"
        );
        self.conn.execute(&sql, params![connected, item])?;
        Ok(())
    }

    pub fn disconnect(&self, table: &str, connected: &[u8], item: &[u8]) -> Result<()> {
        let (table, connected_col, item_col) = Self::connector_columns(table)?;
        let sql = format!("DELETE FROM {table} WHERE {connected_col} = ?1 AND {item_col} = ?2");
        self.conn.execute(&sql, params![connected, item])?;
        Ok(())
    }

    pub fn is_connected(&self, table: &str, connected: &[u8], item: &[u8]) -> Result<bool> {
        let (table, connected_col, item_col) = Self::connector_columns(table)?;
        let sql = format!(
            "SELECT COUNT(*) FROM {table} WHERE {connected_col} = ?1 AND {item_col} = ?2"
        );
        let count: i32 = self
            .conn
            .query_row(&sql, params![connected, item], |row| row.get(0))?;
        Ok(count > 0)
    }

    /// All ids in the item column of a connector table, for one connected id.
    pub fn connected_items(&self, table: &str, connected: &[u8]) -> Result<Vec<Vec<u8>>> {
        let (table, connected_col, item_col) = Self::connector_columns(table)?;
        let sql = format!("SELECT {item_col} FROM {table} WHERE {connected_col} = ?1");
        let mut stmt = self.conn.prepare(&sql)?;
        let rows = stmt
            .query_map(params![connected], |row| row.get::<_, Vec<u8>>(0))?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    // ---- provenance / sync state (used by M2) ----

    pub fn save_item_source(
        &self,
        item_id: &[u8],
        source: &str,
        scope: &str,
        upstream_id: &str,
        snapshot: Option<&str>,
    ) -> Result<()> {
        self.conn.execute(
            "INSERT INTO calendarItemSources (itemId, source, scope, upstreamId, snapshot)
             VALUES (?1, ?2, ?3, ?4, ?5)
             ON CONFLICT(itemId) DO UPDATE SET
               source = ?2, scope = ?3, upstreamId = ?4, snapshot = ?5",
            params![item_id, source, scope, upstream_id, snapshot],
        )?;
        Ok(())
    }

    pub fn get_item_source(
        &self,
        source: &str,
        scope: &str,
        upstream_id: &str,
    ) -> Result<Option<(Vec<u8>, Option<String>)>> {
        Ok(self
            .conn
            .query_row(
                "SELECT itemId, snapshot FROM calendarItemSources
                 WHERE source = ?1 AND scope = ?2 AND upstreamId = ?3",
                params![source, scope, upstream_id],
                |row| Ok((row.get::<_, Vec<u8>>(0)?, row.get::<_, Option<String>>(1)?)),
            )
            .optional()?)
    }
}
/// One `events` row.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EventRow {
    pub id: Vec<u8>,
    pub parent_id: Option<Vec<u8>>,
    pub blocked: bool,
    pub name: String,
    pub description: String,
    pub location: String,
    pub extra: Option<String>,
}

impl EventRow {
    fn from_row(row: &rusqlite::Row) -> rusqlite::Result<Self> {
        Ok(Self {
            id: row.get(0)?,
            parent_id: row.get(1)?,
            blocked: row.get::<_, i32>(2)? != 0,
            name: row.get(3)?,
            description: row.get(4)?,
            location: row.get(5)?,
            extra: row.get(6)?,
        })
    }
}

/// One `calendarItems` row. Times are epoch milliseconds.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CalendarItemRow {
    pub runtime_type: String,
    pub id: Vec<u8>,
    pub name: String,
    pub description: String,
    pub location: String,
    pub event_id: Option<Vec<u8>>,
    pub start: Option<i64>,
    pub end: Option<i64>,
    pub status: String,
    pub category: String,
    pub color: Option<String>,
    pub repeat_type: String,
    pub interval: i32,
    pub variation: i32,
    pub count: i32,
    pub until: Option<i64>,
    pub exceptions: Option<String>,
}

impl CalendarItemRow {
    fn from_row(row: &rusqlite::Row) -> rusqlite::Result<Self> {
        Ok(Self {
            runtime_type: row.get(0)?,
            id: row.get(1)?,
            name: row.get(2)?,
            description: row.get(3)?,
            location: row.get(4)?,
            event_id: row.get(5)?,
            start: row.get(6)?,
            end: row.get(7)?,
            status: row.get(8)?,
            category: row.get(9)?,
            color: row.get(10)?,
            repeat_type: row.get(11)?,
            interval: row.get(12)?,
            variation: row.get(13)?,
            count: row.get(14)?,
            until: row.get(15)?,
            exceptions: row.get(16)?,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn schema_creates_all_tables() {
        let db = Db::open_in_memory().unwrap();
        let count: i32 = db
            .conn()
            .query_row(
                "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
                [],
                |row| row.get(0),
            )
            .unwrap();
        // 8 entity tables + 18 connectors + 2 provenance tables + settings.
        assert_eq!(count, 30);
        let version: i32 = db
            .conn()
            .pragma_query_value(None, "user_version", |row| row.get(0))
            .unwrap();
        assert_eq!(version, SCHEMA_VERSION);
    }

    #[test]
    fn event_roundtrip_and_cascade() {
        let db = Db::open_in_memory().unwrap();
        let event_id = new_id();
        db.save_event(&event_id, None, true, "Matte", "Beskrivning", "Sal 5", None)
            .unwrap();
        let event = db.get_event(&event_id).unwrap().unwrap();
        assert_eq!(event.name, "Matte");
        assert!(event.blocked);

        let item_id = new_id();
        db.save_calendar_item(&CalendarItemRow {
            runtime_type: "FixedCalendarItem".into(),
            id: item_id.to_vec(),
            name: "Lektion".into(),
            description: String::new(),
            location: String::new(),
            event_id: Some(event_id.to_vec()),
            start: Some(1000),
            end: Some(2000),
            status: "confirmed".into(),
            category: "none".into(),
            color: None,
            repeat_type: "daily".into(),
            interval: 1,
            variation: 0,
            count: 0,
            until: None,
            exceptions: None,
        })
        .unwrap();

        // Deleting the event cascades to the calendar item.
        assert!(db.delete_event(&event_id).unwrap());
        assert!(db.get_calendar_item(&item_id).unwrap().is_none());
    }

    #[test]
    fn calendar_items_overlap_window() {
        let db = Db::open_in_memory().unwrap();
        for (name, start, end) in [
            ("fore", 0i64, 100),
            ("overlap", 50, 150),
            ("after", 200, 300),
            ("all-day", 120, 120),
        ] {
            db.save_calendar_item(&CalendarItemRow {
                runtime_type: "FixedCalendarItem".into(),
                id: new_id().to_vec(),
                name: name.into(),
                description: String::new(),
                location: String::new(),
                event_id: None,
                start: Some(start),
                end: Some(end),
                status: "confirmed".into(),
                category: "none".into(),
                color: None,
                repeat_type: "daily".into(),
                interval: 1,
                variation: 0,
                count: 0,
                until: None,
                exceptions: None,
            })
            .unwrap();
        }
        let rows = db.list_calendar_items_between(100, 150, 10, 0).unwrap();
        let names: Vec<&str> = rows.iter().map(|r| r.name.as_str()).collect();
        // "fore" ends exactly at the window start, so it does not overlap.
        assert_eq!(names, vec!["overlap", "all-day"]);
    }

    #[test]
    fn settings_roundtrip() {
        let db = Db::open_in_memory().unwrap();
        assert!(db.get_setting("theme").unwrap().is_none());
        db.set_setting("theme", "dark").unwrap();
        db.set_setting("theme", "light").unwrap();
        assert_eq!(db.get_setting("theme").unwrap().as_deref(), Some("light"));
    }

    #[test]
    fn connectors_work_and_reject_unknown_tables() {
        let db = Db::open_in_memory().unwrap();
        let user_id = new_id();
        let group_id = new_id();
        db.save_user(&user_id, "Elev", "elev@skola.se", None, "070").unwrap();
        db.save_group(&group_id, "Klass 1", None, None).unwrap();

        db.connect("userGroups", &user_id, &group_id).unwrap();
        assert!(db.is_connected("userGroups", &user_id, &group_id).unwrap());
        assert_eq!(db.connected_items("userGroups", &user_id).unwrap(), vec![group_id.clone()]);

        db.disconnect("userGroups", &user_id, &group_id).unwrap();
        assert!(!db.is_connected("userGroups", &user_id, &group_id).unwrap());

        assert!(matches!(
            db.connect("evilTable", &user_id, &group_id),
            Err(Error::UnknownTable(_))
        ));
    }

    #[test]
    fn item_source_upsert_and_lookup() {
        let db = Db::open_in_memory().unwrap();
        let event_id = new_id();
        db.save_event(&event_id, None, false, "Prov", "", "", None).unwrap();
        let item_id = new_id();
        db.save_calendar_item(&CalendarItemRow {
            runtime_type: "FixedCalendarItem".into(),
            id: item_id.to_vec(),
            name: "Prov i matte".into(),
            description: String::new(),
            location: String::new(),
            event_id: Some(event_id.to_vec()),
            start: Some(1),
            end: Some(2),
            status: "confirmed".into(),
            category: "none".into(),
            color: None,
            repeat_type: "daily".into(),
            interval: 1,
            variation: 0,
            count: 0,
            until: None,
            exceptions: None,
        })
        .unwrap();
        db.save_item_source(&item_id, "gtc", "klass1", "up-1", None).unwrap();
        let (found_id, _) = db.get_item_source("gtc", "klass1", "up-1").unwrap().unwrap();
        assert_eq!(found_id, item_id.to_vec());
    }

    #[test]
    fn new_ids_are_unique() {
        let a = new_id();
        let b = new_id();
        assert_ne!(a, b);
        assert_eq!(a.len(), 16);
    }
}
// ---------------------------------------------------------------------------
// M4: alarms (reminders for exams and other items)
// ---------------------------------------------------------------------------

/// One alarm row as stored.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AlarmRow {
    pub id: [u8; 16],
    pub item_id: [u8; 16],
    /// When to remind, epoch milliseconds.
    pub alarm_epoch_ms: i64,
    /// The text the notification shows.
    pub message: String,
    /// Whether the platform already fired it.
    pub notified: bool,
}

impl Db {
    pub fn save_alarm(&self, alarm: &AlarmRow) -> Result<()> {
        self.conn.execute(
            "INSERT INTO alarms (id, itemId, alarmEpochMs, message, notified)
             VALUES (?1, ?2, ?3, ?4, ?5)
             ON CONFLICT(id) DO UPDATE SET
               itemId = ?2, alarmEpochMs = ?3, message = ?4, notified = ?5",
            params![alarm.id, alarm.item_id, alarm.alarm_epoch_ms, alarm.message, alarm.notified as i32],
        )?;
        Ok(())
    }

    pub fn delete_alarm(&self, id: &[u8]) -> Result<bool> {
        Ok(self.conn.execute("DELETE FROM alarms WHERE id = ?1", params![id])? == 1)
    }

    pub fn list_alarms_for_item(&self, item_id: &[u8]) -> Result<Vec<AlarmRow>> {
        let mut stmt = self.conn.prepare(
            "SELECT id, itemId, alarmEpochMs, message, notified FROM alarms
             WHERE itemId = ?1 ORDER BY alarmEpochMs",
        )?;
        let rows = stmt
            .query_map(params![item_id], |row| {
                Ok(AlarmRow {
                    id: row.get(0)?,
                    item_id: row.get(1)?,
                    alarm_epoch_ms: row.get(2)?,
                    message: row.get(3)?,
                    notified: row.get::<_, i32>(4)? != 0,
                })
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    /// Alarms whose time has arrived and that have not fired yet.
    pub fn list_due_alarms(&self, now_epoch_ms: i64) -> Result<Vec<AlarmRow>> {
        let mut stmt = self.conn.prepare(
            "SELECT id, itemId, alarmEpochMs, message, notified FROM alarms
             WHERE alarmEpochMs <= ?1 AND notified = 0 ORDER BY alarmEpochMs",
        )?;
        let rows = stmt
            .query_map(params![now_epoch_ms], |row| {
                Ok(AlarmRow {
                    id: row.get(0)?,
                    item_id: row.get(1)?,
                    alarm_epoch_ms: row.get(2)?,
                    message: row.get(3)?,
                    notified: row.get::<_, i32>(4)? != 0,
                })
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }

    pub fn mark_alarm_notified(&self, id: &[u8]) -> Result<()> {
        self.conn.execute(
            "UPDATE alarms SET notified = 1 WHERE id = ?1",
            params![id],
        )?;
        Ok(())
    }
}

#[cfg(test)]
mod alarm_tests {
    use super::*;

    fn item(db: &Db) -> [u8; 16] {
        let event_id = new_id();
        db.save_event(&event_id, None, false, "Prov", "", "", None).unwrap();
        let item_id = new_id();
        db.save_calendar_item(&CalendarItemRow {
            runtime_type: "FixedCalendarItem".into(),
            id: item_id.to_vec(),
            name: "Prov i matte".into(),
            description: String::new(),
            location: String::new(),
            event_id: Some(event_id.to_vec()),
            start: Some(1_000_000),
            end: Some(2_000_000),
            status: "confirmed".into(),
            category: "prov".into(),
            color: None,
            repeat_type: "daily".into(),
            interval: 1,
            variation: 0,
            count: 0,
            until: None,
            exceptions: None,
        })
        .unwrap();
        item_id
    }

    #[test]
    fn alarms_roundtrip_and_due() {
        let db = Db::open_in_memory().unwrap();
        let item_id = item(&db);
        let alarm = AlarmRow {
            id: new_id(),
            item_id,
            alarm_epoch_ms: 500_000,
            message: "Imorgon: prov".into(),
            notified: false,
        };
        db.save_alarm(&alarm).unwrap();
        assert!(db.list_due_alarms(0).unwrap().is_empty());
        let due = db.list_due_alarms(600_000).unwrap();
        assert_eq!(due.len(), 1);
        assert_eq!(due[0].message, "Imorgon: prov");
        db.mark_alarm_notified(&alarm.id).unwrap();
        assert!(db.list_due_alarms(600_000).unwrap().is_empty());
        assert!(db.delete_alarm(&alarm.id).unwrap());
        assert!(db.list_alarms_for_item(&item_id).unwrap().is_empty());
    }

    #[test]
    fn schema_v2_has_alarms_table() {
        let db = Db::open_in_memory().unwrap();
        let count: i32 = db
            .conn()
            .query_row(
                "SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name='alarms'",
                [],
                |row| row.get(0),
            )
            .unwrap();
        assert_eq!(count, 1);
        let version: i32 = db
            .conn()
            .pragma_query_value(None, "user_version", |row| row.get(0))
            .unwrap();
        assert_eq!(version, 2);
    }
}

impl Db {
    /// Exam rows for the UI: id, name, location, start, end.
    pub fn list_exam_items(&self) -> Result<Vec<(Vec<u8>, String, String, i64, i64)>> {
        let mut stmt = self.conn.prepare(
            "SELECT id, name, location, start, end FROM calendarItems
             WHERE category = 'prov' AND start IS NOT NULL ORDER BY start",
        )?;
        let rows = stmt
            .query_map([], |row| {
                Ok((
                    row.get::<_, Vec<u8>>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, String>(2)?,
                    row.get::<_, i64>(3)?,
                    row.get::<_, i64>(4)?,
                ))
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }
}
impl Db {
    /// Personal calendar rows: id, name, start, end, color.
    pub fn list_personal_items(&self) -> Result<Vec<(Vec<u8>, String, i64, i64, Option<String>)>> {
        let mut stmt = self.conn.prepare(
            "SELECT id, name, start, end, color FROM calendarItems
             WHERE eventId IS NOT NULL AND start IS NOT NULL ORDER BY start",
        )?;
        let rows = stmt
            .query_map([], |row| {
                Ok((
                    row.get::<_, Vec<u8>>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, i64>(2)?,
                    row.get::<_, i64>(3)?,
                    row.get::<_, Option<String>>(4)?,
                ))
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(rows)
    }
}