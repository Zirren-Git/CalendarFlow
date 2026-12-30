package flow.data

import org.json.JSONObject
import org.json.JSONString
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
 * (`created ASC`), there is no dedupe â€” the same request may be queued
 * twice, because the Dart app queues it again every failed send attempt â€”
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
 * Serialises [request] to the flat JSON object the Dart `dart_mappable`
 * generated mapper (`app/lib/models/request.mapper.dart`) writes: id,
 * method, authority, path, headers and body, in that order, with no
 * whitespace â€” the shape `jsonEncode` produces.
 *
 * The values are held in a real `org.json` [JSONObject] (headers as a nested
 * object), but the final string is assembled by hand in the Dart key order:
 * `JSONObject` keeps its keys in a `HashMap`, so `JSONObject.toString()`
 * emits them in an arbitrary, unspecified order. Note the escaping comes
 * from org.json ([JSONObject.quote]); it matches Dart for the characters
 * that matter here (quotes, backslashes, control characters).
 */
internal fun encodeRequest(request: APIRequest): String {
    val headers = JSONObject()
    for ((key, value) in request.headers) {
        headers.put(key, value)
    }
    val json = JSONObject()
        .put("id", request.id)
        .put("method", request.method)
        .put("authority", request.authority)
        .put("path", request.path)
        .put("headers", headers)
        .put("body", request.body)
    return buildString {
        append("{\"id\":").append(json.getInt("id"))
        append(",\"method\":").append(JSONObject.quote(json.getString("method")))
        append(",\"authority\":").append(JSONObject.quote(json.getString("authority")))
        append(",\"path\":").append(JSONObject.quote(json.getString("path")))
        append(",\"headers\":").append(headersToString(json.getJSONObject("headers"), request.headers))
        append(",\"body\":").append(JSONObject.quote(json.getString("body")))
        append('}')
    }
}

/**
 * Renders the headers object in the insertion order of [order] (the caller's
 * map), because `JSONObject` iteration order is undefined and Dart's
 * `jsonEncode` preserves map order. Values are read back from [headers] so
 * the object remains the single source of truth.
 */
private fun headersToString(headers: JSONObject, order: Map<String, String>): String = buildString {
    append('{')
    order.keys.forEachIndexed { index, key ->
        if (index > 0) append(',')
        append(JSONObject.quote(key)).append(':').append(JSONObject.quote(headers.getString(key)))
    }
    append('}')
}

/**
 * Parses a stored `data` value back into an [APIRequest]. Header keys come
 * back in whatever order `JSONObject` yields them; the queue only ever
 * compares or re-sends headers, never their order, so this is safe.
 */
internal fun decodeRequest(json: String): APIRequest {
    val objectValue = JSONObject(json)
    val headerValues = objectValue.getJSONObject("headers")
    val headers = linkedMapOf<String, String>()
    for (key in headerValues.keys()) {
        headers[key] = headerValues.getString(key)
    }
    return APIRequest(
        id = objectValue.getInt("id"),
        method = objectValue.getString("method"),
        authority = objectValue.getString("authority"),
        path = objectValue.getString("path"),
        headers = headers,
        body = objectValue.getString("body"),
    )
}