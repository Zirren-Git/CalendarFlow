package flow.data

import java.sql.PreparedStatement
import java.sql.ResultSet
import java.sql.Types

/**
 * The record repositories: plain SQL over [FlowDatabase], with the same
 * columns and semantics as the Dart database services. Every statement is
 * explicit so the SQL stays auditable against the schema.
 */
class EventRecordRepository(private val db: FlowDatabase) {

    fun insert(event: EventRecord) {
        val sql = "INSERT INTO events (id, parentId, blocked, name, description, location, extra) " +
            "VALUES (?, ?, ?, ?, ?, ?, ?)"
        db.connection.prepareStatement(sql).use { statement ->
            statement.setBytes(1, event.id)
            statement.setBytesOrNull(2, event.parentId)
            statement.setBoolean(3, event.blocked)
            statement.setString(4, event.name)
            statement.setString(5, event.description)
            statement.setString(6, event.location)
            statement.setString(7, event.extra)
            statement.executeUpdate()
        }
    }

    fun update(event: EventRecord) {
        val sql = "UPDATE events SET parentId = ?, blocked = ?, name = ?, description = ?, " +
            "location = ?, extra = ? WHERE id = ?"
        db.connection.prepareStatement(sql).use { statement ->
            statement.setBytesOrNull(1, event.parentId)
            statement.setBoolean(2, event.blocked)
            statement.setString(3, event.name)
            statement.setString(4, event.description)
            statement.setString(5, event.location)
            statement.setString(6, event.extra)
            statement.setBytes(7, event.id)
            statement.executeUpdate()
        }
    }

    fun delete(id: ByteArray) {
        db.connection.prepareStatement("DELETE FROM events WHERE id = ?").use { statement ->
            statement.setBytes(1, id)
            statement.executeUpdate()
        }
    }

    fun get(id: ByteArray): EventRecord? =
        queryOne("SELECT * FROM events WHERE id = ?", id)

    fun all(): List<EventRecord> =
        queryMany("SELECT * FROM events ORDER BY name")

    private fun queryOne(sql: String, id: ByteArray): EventRecord? {
        db.connection.prepareStatement(sql).use { statement ->
            statement.setBytes(1, id)
            statement.executeQuery().use { rows ->
                return if (rows.next()) rows.toEvent() else null
            }
        }
    }

    private fun queryMany(sql: String): List<EventRecord> {
        db.connection.prepareStatement(sql).use { statement ->
            statement.executeQuery().use { rows ->
                val events = mutableListOf<EventRecord>()
                while (rows.next()) events.add(rows.toEvent())
                return events
            }
        }
    }

    private fun ResultSet.toEvent() = EventRecord(
        id = getBytes("id"),
        parentId = getBytesOrNull("parentId"),
        blocked = getBoolean("blocked"),
        name = getString("name"),
        description = getString("description"),
        location = getString("location"),
        extra = getString("extra"),
    )
}

internal fun PreparedStatement.setBytesOrNull(index: Int, value: ByteArray?) {
    if (value == null) setNull(index, Types.BLOB) else setBytes(index, value)
}

internal fun ResultSet.getBytesOrNull(column: String): ByteArray? {
    val bytes = getBytes(column)
    return if (wasNull()) null else bytes
}

internal fun ResultSet.getLongOrNull(column: String): Long? {
    val value = getObject(column)
    return if (wasNull()) null else (value as Number).toLong()
}

internal fun ResultSet.getStringOrNull(column: String): String? {
    val value = getString(column)
    return if (wasNull()) value else value
}

/** Calendar items: the core record. Columns match the `calendarItems` table. */
class CalendarItemRecordRepository(private val db: FlowDatabase) {

    private val columns = "runtimeType, id, name, description, location, eventId, start, end, " +
        "status, category, color, repeatType, interval, variation, count, until, exceptions"

    fun insert(item: CalendarItemRecord) {
        val sql = "INSERT INTO calendarItems ($columns) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        db.connection.prepareStatement(sql).use { statement ->
            statement.setString(1, item.runtimeType)
            statement.setBytes(2, item.id)
            statement.setString(3, item.name)
            statement.setString(4, item.description)
            statement.setString(5, item.location)
            statement.setBytesOrNull(6, item.eventId)
            statement.setLongOrNull(7, item.start)
            statement.setLongOrNull(8, item.end)
            statement.setString(9, item.status)
            statement.setString(10, item.category)
            statement.setString(11, item.color)
            statement.setString(12, item.repeatType)
            statement.setInt(13, item.interval)
            statement.setInt(14, item.variation)
            statement.setInt(15, item.count)
            statement.setLongOrNull(16, item.until)
            statement.setString(17, item.exceptions)
            statement.executeUpdate()
        }
    }

    fun update(item: CalendarItemRecord) {
        val sql = "UPDATE calendarItems SET runtimeType = ?, name = ?, description = ?, " +
            "location = ?, eventId = ?, start = ?, end = ?, status = ?, category = ?, " +
            "color = ?, repeatType = ?, interval = ?, variation = ?, count = ?, until = ?, " +
            "exceptions = ? WHERE id = ?"
        db.connection.prepareStatement(sql).use { statement ->
            statement.setString(1, item.runtimeType)
            statement.setString(2, item.name)
            statement.setString(3, item.description)
            statement.setString(4, item.location)
            statement.setBytesOrNull(5, item.eventId)
            statement.setLongOrNull(6, item.start)
            statement.setLongOrNull(7, item.end)
            statement.setString(8, item.status)
            statement.setString(9, item.category)
            statement.setString(10, item.color)
            statement.setString(11, item.repeatType)
            statement.setInt(12, item.interval)
            statement.setInt(13, item.variation)
            statement.setInt(14, item.count)
            statement.setLongOrNull(15, item.until)
            statement.setString(16, item.exceptions)
            statement.setBytes(17, item.id)
            statement.executeUpdate()
        }
    }

    fun delete(id: ByteArray) {
        db.connection.prepareStatement("DELETE FROM calendarItems WHERE id = ?").use { statement ->
            statement.setBytes(1, id)
            statement.executeUpdate()
        }
    }

    fun get(id: ByteArray): CalendarItemRecord? =
        query("SELECT $columns FROM calendarItems WHERE id = ?", listOf(id))
            .firstOrNull()

    fun all(): List<CalendarItemRecord> =
        query("SELECT $columns FROM calendarItems ORDER BY start", emptyList())

    fun forEvent(eventId: ByteArray): List<CalendarItemRecord> =
        query(
            "SELECT $columns FROM calendarItems WHERE eventId = ? ORDER BY start",
            listOf(eventId),
        )

    private fun query(
        sql: String,
        parameters: List<ByteArray>,
    ): List<CalendarItemRecord> {
        db.connection.prepareStatement(sql).use { statement ->
            for ((index, parameter) in parameters.withIndex()) {
                statement.setBytes(index + 1, parameter)
            }
            statement.executeQuery().use { rows ->
                val items = mutableListOf<CalendarItemRecord>()
                while (rows.next()) items.add(rows.toItem())
                return items
            }
        }
    }

    private fun ResultSet.toItem() = CalendarItemRecord(
        id = getBytes("id"),
        runtimeType = getString("runtimeType"),
        name = getString("name"),
        description = getString("description"),
        location = getString("location"),
        eventId = getBytesOrNull("eventId"),
        start = getLongOrNull("start"),
        end = getLongOrNull("end"),
        status = getString("status"),
        category = getString("category"),
        color = getStringOrNull("color"),
        repeatType = getString("repeatType"),
        interval = getInt("interval"),
        variation = getInt("variation"),
        count = getInt("count"),
        until = getLongOrNull("until"),
        exceptions = getStringOrNull("exceptions"),
    )
}

private fun PreparedStatement.setLongOrNull(index: Int, value: Long?) {
    if (value == null) setNull(index, Types.INTEGER) else setLong(index, value)
}

/**
 * Provenance for source-managed items: which import installed an item, its
 * upstream id, and the snapshot it arrived with. Keyed by item id, matching
 * the `calendarItemSources` table.
 */
class ProvenanceRepository(private val db: FlowDatabase) {

    /** Stores the provenance row, replacing any row the item already had. */
    fun upsert(record: ProvenanceRecord) {
        val sql = "INSERT INTO calendarItemSources (itemId, source, scope, upstreamId, snapshot) " +
            "VALUES (?, ?, ?, ?, ?) " +
            "ON CONFLICT(itemId) DO UPDATE SET " +
            "source = excluded.source, scope = excluded.scope, " +
            "upstreamId = excluded.upstreamId, snapshot = excluded.snapshot"
        db.connection.prepareStatement(sql).use { statement ->
            statement.setBytes(1, record.itemId)
            statement.setString(2, record.source)
            statement.setString(3, record.scope)
            statement.setString(4, record.upstreamId)
            statement.setString(5, record.snapshot)
            statement.executeUpdate()
        }
    }

    fun delete(itemId: ByteArray) {
        db.connection.prepareStatement(
            "DELETE FROM calendarItemSources WHERE itemId = ?",
        ).use { statement ->
            statement.setBytes(1, itemId)
            statement.executeUpdate()
        }
    }

    /** The provenance rows written by one import, optionally one scope. */
    fun findBySource(source: String, scope: String? = null): List<ProvenanceRecord> {
        val sql = if (scope == null) {
            "SELECT itemId, source, scope, upstreamId, snapshot " +
                "FROM calendarItemSources WHERE source = ?"
        } else {
            "SELECT itemId, source, scope, upstreamId, snapshot " +
                "FROM calendarItemSources WHERE source = ? AND scope = ?"
        }
        db.connection.prepareStatement(sql).use { statement ->
            statement.setString(1, source)
            if (scope != null) statement.setString(2, scope)
            statement.executeQuery().use { rows ->
                val records = mutableListOf<ProvenanceRecord>()
                while (rows.next()) {
                    records.add(
                        ProvenanceRecord(
                            itemId = rows.getBytes("itemId"),
                            source = rows.getString("source"),
                            scope = rows.getString("scope"),
                            upstreamId = rows.getString("upstreamId"),
                            snapshot = rows.getStringOrNull("snapshot"),
                        ),
                    )
                }
                return records
            }
        }
    }
}
