package flow.data

import java.sql.Connection
import java.sql.DriverManager

/**
 * One queued HTTP call, ported from the Dart `APIRequest`
 * (`app/lib/models/request.dart`). The fields mirror the Dart model exactly:
 * [id] is the Dart-side id (default -1), [method], [authority] and [path]
 * describe the call, [headers] carries the request headers and [body] is the
 * raw request body.
 */
data class APIRequest(
    val id: Int = -1,
    val method: String,
    val authority: String,
    val path: String,
    val headers: Map<String, String> = emptyMap(),
    val body: String = "",
)

/**
 * One queued row: the database row id plus the request it holds. This mirrors
 * the Dart `ConnectedModel<int, APIRequest>` that `getRequests` returns, and
 * is what `RemoteService.synchronize` deletes after a successful send.
 */
data class QueuedRequest(
    val source: Int,
    val request: APIRequest,
)

/**
 * The offline request queue, ported from the Dart `RequestDatabaseService`
 * (`app/lib/api/storage/remote/service.dart`).
 *
 * On the Dart side the queue lives in its own small database, separate from
 * the main flow.db, so this store manages its own SQLite file: pass its path
 * to the constructor and it opens (creating it if needed) that file. The
 * table schema is a 1:1 port of the Dart schema: an auto-increment integer
 * row id, the millisecond timestamp the request was queued at (`created`)
 * and the request itself serialised as JSON text (`data`).
 *
 * Queue semantics match the Dart service: rows come back in insertion order
 * (`created ASC`), there is no dedupe — the same request may be queued
 * twice, because the Dart app queues it again every failed send attempt —
 * and removal by row id returns whether a row was actually deleted. The
 * delete-after-success loop itself lives in the sync layer that uses this
 * queue, exactly as `RemoteService.synchronize` does on the Dart side.
 */
class RequestQueueStore(filePath: String) : AutoCloseable {
    private val connection: Connection =
        DriverManager.getConnection("jdbc:sqlite:$filePath")

    init {
        execute(
            """
            CREATE TABLE IF NOT EXISTS request (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              created INTEGER NOT NULL,
              data TEXT NOT NULL
            )
            """.trimIndent(),
        )
    }

    /**
     * Queues [request] and returns the new row id, mirroring the Dart
     * `createRequest`. The `created` stamp is the current time in
     * milliseconds, like `DateTime.now().millisecondsSinceEpoch` in Dart.
     */
    fun addRequest(request: APIRequest): Int {
        val sql = "INSERT INTO request (created, data) VALUES (?, ?)"
        val statement = connection.prepareStatement(sql)
        try {
            statement.setLong(1, System.currentTimeMillis())
            statement.setString(2, encodeRequest(request))
            statement.executeUpdate()
            val keys = statement.generatedKeys
            try {
                return if (keys.next()) keys.getInt(1) else -1
            } finally {
                keys.close()
            }
        } finally {
            statement.close()
        }
    }

    /**
     * The queued requests oldest first, mirroring the Dart `getRequests`
     * (offset 0, limit 50 by default, ordered by `created ASC`).
     */
    fun getRequests(offset: Int = 0, limit: Int = 50): List<QueuedRequest> {
        val sql = "SELECT id, data FROM request ORDER BY created ASC LIMIT ? OFFSET ?"
        val statement = connection.prepareStatement(sql)
        val queued = mutableListOf<QueuedRequest>()
        try {
            statement.setInt(1, limit)
            statement.setInt(2, offset)
            val rows = statement.executeQuery()
            try {
                while (rows.next()) {
                    queued.add(
                        QueuedRequest(
                            source = rows.getInt("id"),
                            request = decodeRequest(rows.getString("data")),
                        ),
                    )
                }
            } finally {
                rows.close()
            }
        } finally {
            statement.close()
        }
        return queued
    }

    /**
     * Removes the row with the given id, mirroring the Dart `deleteRequest`.
     * Returns true when exactly one row was deleted.
     */
    fun deleteRequest(id: Int): Boolean {
        val statement = connection.prepareStatement("DELETE FROM request WHERE id = ?")
        try {
            statement.setInt(1, id)
            return statement.executeUpdate() == 1
        } finally {
            statement.close()
        }
    }

    override fun close() {
        connection.close()
    }

    private fun execute(sql: String) {
        val statement = connection.createStatement()
        try {
            statement.execute(sql)
        } finally {
            statement.close()
        }
    }
}

/**
 * Minimal JSON (de)serialisation for [APIRequest], replacing the Dart
 * `dart_mappable` generated mapper. The stored shape is the flat object the
 * Dart mapper writes: id, method, authority, path, headers and body, in that
 * order. Only what this module writes is read back, so [decodeRequest] is a
 * small hand-written parser for exactly that shape rather than a general
 * JSON library — worth knowing if the stored format ever changes.
 */
internal fun encodeRequest(request: APIRequest): String = buildString {
    append('{')
    append("\"id\":").append(request.id)
    append(",\"method\":").append(encodeString(request.method))
    append(",\"authority\":").append(encodeString(request.authority))
    append(",\"path\":").append(encodeString(request.path))
    append(",\"headers\":{")
    request.headers.entries.forEachIndexed { index, (key, value) ->
        if (index > 0) append(',')
        append(encodeString(key)).append(':').append(encodeString(value))
    }
    append("},\"body\":").append(encodeString(request.body))
    append('}')
}

internal fun decodeRequest(json: String): APIRequest {
    val objectValue = MiniJson(json).parseObject()
    val headers = linkedMapOf<String, String>()
    for ((key, value) in objectValue["headers"] as Map<*, *>) {
        headers[key as String] = value as String
    }
    return APIRequest(
        id = (objectValue["id"] as Number).toInt(),
        method = objectValue["method"] as String,
        authority = objectValue["authority"] as String,
        path = objectValue["path"] as String,
        headers = headers,
        body = objectValue["body"] as String,
    )
}

private fun encodeString(value: String): String = buildString {
    append('"')
    for (character in value) {
        when (character) {
            '"' -> append("\\\"")
            '\\' -> append("\\\\")
            '\n' -> append("\\n")
            '\r' -> append("\\r")
            '\t' -> append("\\t")
            else -> if (character < ' ') {
                append("\\u%04x".format(character.code))
            } else {
                append(character)
            }
        }
    }
    append('"')
}

/**
 * A tiny recursive-descent JSON parser covering the subset the queue stores:
 * objects, strings, integers and (for the header map) nested objects. It is
 * deliberately minimal; only data written by [encodeRequest] is parsed.
 */
private class MiniJson(private val text: String) {
    private var index = 0

    fun parseObject(): Map<String, Any?> {
        expect('{')
        val result = linkedMapOf<String, Any?>()
        skipWhitespace()
        if (text[index] == '}') {
            index++
            return result
        }
        while (true) {
            skipWhitespace()
            val key = parseString()
            expect(':')
            result[key] = parseValue()
            skipWhitespace()
            when (text[index]) {
                ',' -> index++
                '}' -> {
                    index++
                    return result
                }
                else -> error("Bad JSON at $index")
            }
        }
    }

    private fun parseValue(): Any? {
        skipWhitespace()
        val character = text[index]
        return when {
            character == '"' -> parseString()
            character == '{' -> parseObject()
            character == '-' || character.isDigit() -> parseNumber()
            else -> error("Bad JSON value at $index")
        }
    }

    private fun parseNumber(): Long {
        val start = index
        if (text[index] == '-') index++
        while (index < text.length && text[index].isDigit()) index++
        return text.substring(start, index).toLong()
    }

    private fun parseString(): String {
        expect('"')
        val builder = StringBuilder()
        while (true) {
            val character = text[index++]
            when (character) {
                '"' -> return builder.toString()
                '\\' -> when (val escaped = text[index++]) {
                    '"' -> builder.append('"')
                    '\\' -> builder.append('\\')
                    '/' -> builder.append('/')
                    'n' -> builder.append('\n')
                    'r' -> builder.append('\r')
                    't' -> builder.append('\t')
                    'b' -> builder.append('\u0008')
                    'f' -> builder.append('\u000c')
                    'u' -> {
                        builder.append(text.substring(index, index + 4).toInt(16).toChar())
                        index += 4
                    }
                    else -> error("Bad escape at ${index - 1}")
                }
                else -> builder.append(character)
            }
        }
    }

    private fun expect(character: Char) {
        skipWhitespace()
        if (index >= text.length || text[index] != character) {
            error("Expected $character at $index")
        }
        index++
    }

    private fun skipWhitespace() {
        while (index < text.length && text[index].isWhitespace()) index++
    }
}