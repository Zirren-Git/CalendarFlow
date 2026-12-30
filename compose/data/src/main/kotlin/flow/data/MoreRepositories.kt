package flow.data

import java.sql.PreparedStatement

/**
 * The remaining record repositories and the link connectors, in the same
 * explicit-SQL style as [EventRecordRepository]. Columns match the schema
 * one-for-one.
 */

/** Runs one write statement with the given bindings. */
private fun FlowDatabase.exec(sql: String, bind: PreparedStatement.() -> Unit) {
    connection.prepareStatement(sql).use { statement ->
        statement.bind()
        statement.executeUpdate()
    }
}

/** Runs one read statement and maps every row. */
private fun FlowDatabase.read(sql: String, map: (java.sql.ResultSet) -> Any?): List<Any?> {
    connection.prepareStatement(sql).use { statement ->
        statement.executeQuery().use { rows ->
            val results = mutableListOf<Any?>()
            while (rows.next()) results.add(map(rows))
            return results
        }
    }
}

/** Runs one read statement, binds the id, maps the first row or null. */
private fun FlowDatabase.readOne(
    sql: String,
    id: ByteArray,
    map: (java.sql.ResultSet) -> Any?,
): Any? = connection.prepareStatement(sql).use { statement ->
    statement.setBytes(1, id)
    statement.executeQuery().use { rows ->
        if (rows.next()) map(rows) else null
    }
}

class NotebookRecordRepository(private val db: FlowDatabase) {
    fun insert(r: NotebookRecord) = db.exec(
        "INSERT INTO notebooks (id, name, description) VALUES (?, ?, ?)",
    ) {
        setBytes(1, r.id); setString(2, r.name); setString(3, r.description)
    }
    fun delete(id: ByteArray) =
        db.exec("DELETE FROM notebooks WHERE id = ?", { setBytes(1, id) })
    fun get(id: ByteArray): NotebookRecord? = db.readOne(
        "SELECT id, name, description FROM notebooks WHERE id = ?", id,
    ) { rs ->
        NotebookRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"))
    } as NotebookRecord?
    @Suppress("UNCHECKED_CAST")
    fun all(): List<NotebookRecord> =
        db.read("SELECT id, name, description FROM notebooks ORDER BY name") { rs ->
            NotebookRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"))
        } as List<NotebookRecord>
}

class NoteRecordRepository(private val db: FlowDatabase) {
    fun insert(r: NoteRecord) = db.exec(
        "INSERT INTO notes (id, name, description, status, priority, notebookId, parentId) " +
            "VALUES (?, ?, ?, ?, ?, ?, ?)",
    ) {
        setBytes(1, r.id); setString(2, r.name); setString(3, r.description)
        setString(4, r.status); setInt(5, r.priority)
        setBytesOrNull(6, r.notebookId); setBytesOrNull(7, r.parentId)
    }
    fun update(r: NoteRecord) = db.exec(
        "UPDATE notes SET name = ?, description = ?, status = ?, priority = ?, " +
            "notebookId = ?, parentId = ? WHERE id = ?",
    ) {
        setString(1, r.name); setString(2, r.description); setString(3, r.status)
        setInt(4, r.priority); setBytesOrNull(5, r.notebookId); setBytesOrNull(6, r.parentId)
        setBytes(7, r.id)
    }
    fun delete(id: ByteArray) =
        db.exec("DELETE FROM notes WHERE id = ?", { setBytes(1, id) })
    fun get(id: ByteArray): NoteRecord? = db.readOne(
        "SELECT id, name, description, status, priority, notebookId, parentId " +
            "FROM notes WHERE id = ?", id,
    ) { rs -> toNote(rs) } as NoteRecord?
    @Suppress("UNCHECKED_CAST")
    fun all(): List<NoteRecord> = db.read(
        "SELECT id, name, description, status, priority, notebookId, parentId FROM notes",
    ) { rs -> toNote(rs) } as List<NoteRecord>

    private fun toNote(rs: java.sql.ResultSet) = NoteRecord(
        id = rs.getBytes("id"),
        name = rs.getString("name"),
        description = rs.getString("description"),
        status = rs.getString("status"),
        priority = rs.getInt("priority"),
        notebookId = rs.getBytesOrNull("notebookId"),
        parentId = rs.getBytesOrNull("parentId"),
    )
}

class LabelRecordRepository(private val db: FlowDatabase) {
    fun insert(r: LabelRecord) = db.exec(
        "INSERT INTO labels (id, name, description, color) VALUES (?, ?, ?, ?)",
    ) {
        setBytes(1, r.id); setString(2, r.name); setString(3, r.description); setInt(4, r.color)
    }
    fun update(r: LabelRecord) = db.exec(
        "UPDATE labels SET name = ?, description = ?, color = ? WHERE id = ?",
    ) {
        setString(1, r.name); setString(2, r.description); setInt(3, r.color); setBytes(4, r.id)
    }
    fun delete(id: ByteArray) =
        db.exec("DELETE FROM labels WHERE id = ?", { setBytes(1, id) })
    fun get(id: ByteArray): LabelRecord? = db.readOne(
        "SELECT id, name, description, color FROM labels WHERE id = ?", id,
    ) { rs ->
        LabelRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"), rs.getInt("color"))
    } as LabelRecord?
    @Suppress("UNCHECKED_CAST")
    fun all(): List<LabelRecord> = db.read(
        "SELECT id, name, description, color FROM labels ORDER BY name",
    ) { rs ->
        LabelRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"), rs.getInt("color"))
    } as List<LabelRecord>
}

class ResourceRecordRepository(private val db: FlowDatabase) {
    fun insert(r: ResourceRecord) = db.exec(
        "INSERT INTO resources (id, name, description, address) VALUES (?, ?, ?, ?)",
    ) {
        setBytes(1, r.id); setString(2, r.name); setString(3, r.description); setString(4, r.address)
    }
    fun delete(id: ByteArray) =
        db.exec("DELETE FROM resources WHERE id = ?", { setBytes(1, id) })
    fun get(id: ByteArray): ResourceRecord? = db.readOne(
        "SELECT id, name, description, address FROM resources WHERE id = ?", id,
    ) { rs ->
        ResourceRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"), rs.getString("address"))
    } as ResourceRecord?
    @Suppress("UNCHECKED_CAST")
    fun all(): List<ResourceRecord> = db.read(
        "SELECT id, name, description, address FROM resources ORDER BY name",
    ) { rs ->
        ResourceRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"), rs.getString("address"))
    } as List<ResourceRecord>
}

class UserRecordRepository(private val db: FlowDatabase) {
    fun insert(r: UserRecord) = db.exec(
        "INSERT INTO users (id, name, email, description, phone, image) VALUES (?, ?, ?, ?, ?, ?)",
    ) {
        setBytes(1, r.id); setString(2, r.name); setString(3, r.email)
        setString(4, r.description); setString(5, r.phone)
        if (r.image == null) setNull(6, java.sql.Types.BLOB) else setBytes(6, r.image)
    }
    fun delete(id: ByteArray) =
        db.exec("DELETE FROM users WHERE id = ?", { setBytes(1, id) })
    fun get(id: ByteArray): UserRecord? = db.readOne(
        "SELECT id, name, email, description, phone, image FROM users WHERE id = ?", id,
    ) { rs ->
        UserRecord(
            rs.getBytes("id"), rs.getString("name"), rs.getString("email"),
            rs.getString("description"), rs.getString("phone"), rs.getBytesOrNull("image"),
        )
    } as UserRecord?
    @Suppress("UNCHECKED_CAST")
    fun all(): List<UserRecord> = db.read(
        "SELECT id, name, email, description, phone, image FROM users ORDER BY name",
    ) { rs ->
        UserRecord(
            rs.getBytes("id"), rs.getString("name"), rs.getString("email"),
            rs.getString("description"), rs.getString("phone"), rs.getBytesOrNull("image"),
        )
    } as List<UserRecord>
}

class GroupRecordRepository(private val db: FlowDatabase) {
    fun insert(r: GroupRecord) = db.exec(
        "INSERT INTO groups (id, name, description, parentId) VALUES (?, ?, ?, ?)",
    ) {
        setBytes(1, r.id); setString(2, r.name); setString(3, r.description); setBytesOrNull(4, r.parentId)
    }
    fun delete(id: ByteArray) =
        db.exec("DELETE FROM groups WHERE id = ?", { setBytes(1, id) })
    fun get(id: ByteArray): GroupRecord? = db.readOne(
        "SELECT id, name, description, parentId FROM groups WHERE id = ?", id,
    ) { rs ->
        GroupRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"), rs.getBytesOrNull("parentId"))
    } as GroupRecord?
    @Suppress("UNCHECKED_CAST")
    fun all(): List<GroupRecord> = db.read(
        "SELECT id, name, description, parentId FROM groups ORDER BY name",
    ) { rs ->
        GroupRecord(rs.getBytes("id"), rs.getString("name"), rs.getString("description"), rs.getBytesOrNull("parentId"))
    } as List<GroupRecord>
}

/**
 * The link tables: connect, disconnect, read, and permissions, built from
 * [Schema.Connector] so one class serves all eighteen link tables. Column
 * order in every statement follows the connector definition, never a guess.
 */
class ConnectorRepository(private val db: FlowDatabase) {

    private fun connector(table: String) =
        Schema.connectors.first { it.table == table }

    /** Links [connectId] to [itemId]; repeated calls are no-ops, like Dart. */
    fun connect(
        table: String,
        connectId: ByteArray,
        itemId: ByteArray,
        permission: Int? = null,
    ) {
        val c = connector(table)
        if (isConnected(table, connectId, itemId)) return
        val columns = buildString {
            append("${c.itemColumn}, ${c.connectedColumn}")
            if (c.permission) append(", permission")
        }
        val marks = if (c.permission) "?, ?, ?" else "?, ?"
        db.exec("INSERT INTO ${c.table} ($columns) VALUES ($marks)") {
            setBytes(1, itemId)
            setBytes(2, connectId)
            // The Dart connect defaults the permission to `read`, index 0.
            if (c.permission) setInt(3, permission ?: 0)
        }
    }

    fun disconnect(table: String, connectId: ByteArray, itemId: ByteArray) {
        val c = connector(table)
        db.exec(
            "DELETE FROM ${c.table} WHERE ${c.itemColumn} = ? AND ${c.connectedColumn} = ?",
        ) {
            setBytes(1, itemId)
            setBytes(2, connectId)
        }
    }

    fun isConnected(table: String, connectId: ByteArray, itemId: ByteArray): Boolean {
        val c = connector(table)
        val found = db.connection.prepareStatement(
            "SELECT 1 FROM ${c.table} WHERE ${c.itemColumn} = ? AND ${c.connectedColumn} = ? LIMIT 1",
        ).use { statement ->
            statement.setBytes(1, itemId)
            statement.setBytes(2, connectId)
            statement.executeQuery().use { it.next() }
        }
        return found
    }

    /** The permission of one link, or null when the table has none. */
    fun getPermission(table: String, connectId: ByteArray, itemId: ByteArray): Int? {
        val c = connector(table)
        if (!c.permission) return null
        return db.connection.prepareStatement(
            "SELECT permission FROM ${c.table} " +
                "WHERE ${c.itemColumn} = ? AND ${c.connectedColumn} = ?",
        ).use { statement ->
            statement.setBytes(1, itemId)
            statement.setBytes(2, connectId)
            statement.executeQuery().use { rows ->
                if (rows.next()) rows.getInt("permission") else null
            }
        }
    }

    /** Ids of the items one record links to. */
    @Suppress("UNCHECKED_CAST")
    fun itemsOf(table: String, connectId: ByteArray): List<ByteArray> {
        val c = connector(table)
        return db.connection.prepareStatement(
            "SELECT ${c.itemColumn} FROM ${c.table} WHERE ${c.connectedColumn} = ?",
        ).use { statement ->
            statement.setBytes(1, connectId)
            statement.executeQuery().use { rows ->
                val ids = mutableListOf<ByteArray>()
                while (rows.next()) ids.add(rows.getBytes(1))
                ids
            }
        }
    }

    /** Ids of the records that link to one item. */
    @Suppress("UNCHECKED_CAST")
    fun connectedOf(table: String, itemId: ByteArray): List<ByteArray> {
        val c = connector(table)
        return db.connection.prepareStatement(
            "SELECT ${c.connectedColumn} FROM ${c.table} WHERE ${c.itemColumn} = ?",
        ).use { statement ->
            statement.setBytes(1, itemId)
            statement.executeQuery().use { rows ->
                val ids = mutableListOf<ByteArray>()
                while (rows.next()) ids.add(rows.getBytes(1))
                ids
            }
        }
    }
}
