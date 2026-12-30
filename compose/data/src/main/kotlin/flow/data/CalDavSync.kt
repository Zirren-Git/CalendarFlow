package flow.data

import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.util.Base64
import uniffi.flow_core.IcalEvent
import uniffi.flow_core.IcalTodo
import uniffi.flow_core.calendarQueryBody
import uniffi.flow_core.parseIcal
import uniffi.flow_core.parseReport

/**
 * The CalDAV synchronize flow, ported from the Dart
 * `RemoteService.synchronize` / `CalDavRemoteService.synchronize`
 * (`app/lib/api/storage/remote/service.dart`, `caldav.dart`) and the
 * `syncDataFromReport` mapping in `rust_sync.dart`. HTTP goes through the
 * [HttpSender] seam so tests can fake it; parsing stays in the Rust core.
 */

/** One HTTP round trip: the status code and the response body, if any. */
data class HttpResult(val status: Int, val body: String?)

/** The HTTP seam the sync client talks to; faked in tests. */
interface HttpSender {
    fun send(method: String, url: String, headers: Map<String, String>, body: String?): HttpResult
}

/**
 * The real sender: the JDK built-in `java.net.http.HttpClient`, so the port
 * needs no new HTTP dependency. One client is shared, like the Dart
 * `http.Client` per synchronize call.
 */
class HttpSenderJdk(
    private val client: HttpClient = HttpClient.newBuilder().build(),
) : HttpSender {
    override fun send(method: String, url: String, headers: Map<String, String>, body: String?): HttpResult {
        val builder = HttpRequest.newBuilder(URI.create(url))
        val publisher = if (body == null) {
            HttpRequest.BodyPublishers.noBody()
        } else {
            HttpRequest.BodyPublishers.ofString(body, Charsets.UTF_8)
        }
        builder.method(method, publisher)
        for ((key, value) in headers) builder.header(key, value)
        val response = client.send(
            builder.build(),
            HttpResponse.BodyHandlers.ofString(Charsets.UTF_8),
        )
        return HttpResult(response.statusCode(), response.body())
    }
}

/**
 * The Dart `RemoteSyncException`: thrown after the queue drain when at least
 * one queued request could not be uploaded. The Dart version only carries the
 * count; this one carries the failed [failed] rows so callers (and tests) can
 * see exactly which requests stayed queued.
 */
class SyncFailureException(val failed: List<QueuedRequest>) : Exception(
    buildString {
        append(failed.size)
        append(" offline change")
        if (failed.size != 1) append('s')
        append(" could not be uploaded. Check the connection and account ")
        append("credentials, then try again.")
    },
)

/**
 * The Dart `buildAuthorizationHeaders`: Basic auth over `username:password`,
 * or no headers at all when both are empty.
 */
internal fun buildAuthorizationHeaders(username: String, password: String?): Map<String, String> {
    val currentPassword = password ?: ""
    if (username.isEmpty() && currentPassword.isEmpty()) return emptyMap()
    val token = Base64.getEncoder()
        .encodeToString("$username:$currentPassword".toByteArray(Charsets.UTF_8))
    return mapOf("Authorization" to "Basic $token")
}

/**
 * The URL a queued [APIRequest] sends to, mirroring `APIRequest.send` in
 * `app/lib/models/request.dart`: the authority with one trailing slash, then
 * the path without its leading slash (skipped entirely when empty).
 */
internal fun requestUrl(request: APIRequest): String {
    var uri = request.authority
    if (!uri.endsWith("/")) uri += "/"
    var path = request.path
    if (path.startsWith("/")) path = path.substring(1)
    if (path.isNotEmpty()) uri += path
    return uri
}

/** The Dart `CalDavExtraProperties` JSON: `{"etag":"...","path":"..."}`. */
internal fun calDavExtraJson(etag: String, path: String): String =
    "{\"etag\":${jsonQuote(etag)},\"path\":${jsonQuote(path)}}"

/** The Dart `_eventStatus` mapping from the core's lower-case status. */
internal fun eventStatus(status: String): String = when (status) {
    "tentative" -> "draft"
    "cancelled" -> "cancelled"
    else -> "confirmed"
}

/** The Dart `_noteStatus` mapping from the core's lower-case status. */
internal fun noteStatus(status: String): String = when (status) {
    "done" -> "done"
    "in_progress" -> "inProgress"
    else -> "todo"
}

/** The Dart `_repeatType` mapping from the core's raw freq code. */
internal fun repeatType(freq: Int): String = when (freq) {
    1 -> "weekly"
    2 -> "monthly"
    3 -> "yearly"
    else -> "daily"
}

/**
 * The Dart `_encodeBitMask`: the first [min]..[max] values as one bit per
 * value. Weekly uses Dart weekday numbers (Monday = 1 .. Sunday = 7),
 * monthly the month days (1 .. 31).
 */
internal fun encodeBitMask(values: Iterable<Int>, min: Int, max: Int): Int {
    var mask = 0
    for (value in values.toSet()) {
        if (value < min || value > max) continue
        mask = mask or (1 shl (value - min))
    }
    return mask
}

/**
 * The port of `syncDataFromReport` in `rust_sync.dart`: parse a multistatus
 * REPORT body, then map every entry to the records the import stores.
 *
 * Datetimes land in the database as epoch **seconds**, like the Dart side:
 * `SecondsDateTimeMapper` (`api/lib/helpers/mapper.dart`) serialises every
 * Dart `DateTime` with `secondsSinceEpoch`, so the Rust `epochMs` values are
 * divided by 1000 here to keep stored rows identical.
 */
internal fun mapReportToCachedData(xml: String): CachedData {
    val entries = parseReport(xml)
    if (entries.isEmpty()) return CachedData()

    val events = mutableListOf<EventRecord>()
    val notebooks = mutableListOf<NotebookRecord>()
    val items = mutableListOf<CalendarItemRecord>()
    val notes = mutableListOf<NoteRecord>()

    for (entry in entries) {
        val href = entry.href
        val name = href.substring(href.lastIndexOf('/') + 1)
        // The Dart side generates a fresh random id per entry (`createUniqueUint8List`).
        val id = RecordIds.newId()
        events.add(
            EventRecord(
                id = id,
                name = name,
                extra = calDavExtraJson(entry.etag, href),
            ),
        )
        notebooks.add(NotebookRecord(id = id, name = name))

        val doc = parseIcal(entry.calendarData)
        for (item in doc.items) items.add(mapItem(item, id))
        for (note in doc.notes) notes.add(mapNote(note, id))
    }

    return CachedData(
        events = events,
        notebooks = notebooks,
        items = items,
        notes = notes,
    )
}

/**
 * The Dart `_item`: one VEVENT becomes a fixed or a repeating calendar item.
 * The database stores `start`, `end` and `until` in epoch seconds (see
 * [mapReportToCachedData]); `exceptions` is a JSON list of epoch seconds,
 * deduplicated and sorted like the Dart converter.
 */
private fun mapItem(item: IcalEvent, eventId: ByteArray): CalendarItemRecord {
    val rule = item.rrule
    val start = item.start?.let { it.epochMs / 1000 }
    val end = item.end?.let { it.epochMs / 1000 }
    val status = eventStatus(item.status)
    if (rule == null) {
        // Dart's FixedCalendarItem has no recurrence fields, so the row keeps
        // the column defaults: daily, interval 1, variation 0, count 0.
        return CalendarItemRecord(
            id = RecordIds.newId(),
            runtimeType = "FixedCalendarItem",
            name = item.name,
            description = item.description,
            location = item.location,
            eventId = eventId,
            start = start,
            end = end,
            status = status,
        )
    }
    val freq = rule.freq.toInt()
    val exceptions = item.exdates.distinct().sorted()
    return CalendarItemRecord(
        id = RecordIds.newId(),
        runtimeType = "RepeatingCalendarItem",
        name = item.name,
        description = item.description,
        location = item.location,
        eventId = eventId,
        start = start,
        end = end,
        status = status,
        repeatType = repeatType(freq),
        interval = rule.interval.toInt(),
        variation = when (freq) {
            1 -> encodeBitMask(rule.byWeekDays.map { it.toInt() }, min = 1, max = 7)
            2 -> encodeBitMask(rule.byMonthDays.map { it.toInt() }, min = 1, max = 31)
            else -> 0
        },
        count = rule.count.toInt(),
        until = rule.until?.let { it.epochMs / 1000 },
        exceptions = exceptions.joinToString(",", "[", "]"),
    )
}

/**
 * The Dart `_note`: one VTODO becomes a note in the entry's notebook. The
 * Dart `Note` is created without an id, so the service generates one
 * ([RecordIds.newId] mirrors `createUniqueUint8List`).
 */
private fun mapNote(note: IcalTodo, notebookId: ByteArray): NoteRecord = NoteRecord(
    id = RecordIds.newId(),
    name = note.name,
    description = note.description,
    status = noteStatus(note.status),
    priority = note.priority.toInt(),
    notebookId = notebookId,
)

/**
 * The CalDAV sync client. [synchronize] mirrors
 * `CalDavRemoteService.synchronize`: first drain the offline request queue
 * (throwing [SyncFailureException] like the Dart `RemoteSyncException`, which
 * stops the REPORT from being sent), then send the calendar-query REPORT,
 * parse it in the Rust core and import the result.
 */
class CalDavSyncClient(
    private val storage: CalDavStorage,
    private val password: String?,
    private val sender: HttpSender,
    private val queue: RequestQueueStore,
    private val db: FlowDatabase,
) {

    fun synchronize() {
        drainQueue()

        // The Dart request: REPORT on the storage url, Depth 1, the Rust
        // calendar-query body and Basic auth (same rule as Dart).
        val headers = linkedMapOf(
            "Depth" to "1",
            "Content-Type" to "application/xml; charset=utf-8",
        )
        headers.putAll(buildAuthorizationHeaders(storage.username, password))
        val result = sender.send("REPORT", storage.url, headers, calendarQueryBody())
        if (result.status < 200 || result.status >= 300) {
            throw IllegalStateException(
                "Failed to synchronize CalDAV source: ${result.status}",
            )
        }

        // `syncDataFromReport` returns null for an empty body and the Dart
        // code then skips the import; an empty CachedData is that case here.
        val data = mapReportToCachedData(result.body ?: "")
        if (data.events.isEmpty() && data.notebooks.isEmpty() &&
            data.items.isEmpty() && data.notes.isEmpty()
        ) {
            return
        }
        importCachedData(data)
    }

    /**
     * The Dart `RemoteService.synchronize` queue drain: send every queued
     * request, delete the row on 2xx, keep it otherwise. When anything
     * failed, throw [SyncFailureException] listing the failed rows — the
     * Dart version counts them and throws `RemoteSyncException`, and like
     * Dart this stops before the REPORT is sent.
     */
    internal fun drainQueue() {
        val requests = queue.getRequests()
        val failed = mutableListOf<QueuedRequest>()
        for (queued in requests) {
            val request = queued.request
            try {
                val response = sender.send(
                    request.method,
                    requestUrl(request),
                    request.headers,
                    request.body,
                )
                if (response.status in 200..299) {
                    queue.deleteRequest(queued.source)
                } else {
                    failed.add(queued)
                }
            } catch (_: Exception) {
                failed.add(queued)
            }
        }
        if (failed.isNotEmpty()) throw SyncFailureException(failed)
    }

    /**
     * The Dart `SourceService.import`: with [clear], wipe events, notes and
     * calendar items first, then insert the batch. The Dart order is kept —
     * events, then notebooks, then notes, then items — and notebooks are
     * *not* cleared, exactly like Dart (a repeated sync adds fresh notebook
     * rows with fresh ids each time).
     */
    internal fun importCachedData(data: CachedData, clear: Boolean = true) {
        val events = EventRecordRepository(db)
        val notebooks = NotebookRecordRepository(db)
        val notes = NoteRecordRepository(db)
        val items = CalendarItemRecordRepository(db)

        if (clear) deleteAll("events")
        for (event in data.events) events.insert(event)
        if (clear) deleteAll("notes")
        for (notebook in data.notebooks) notebooks.insert(notebook)
        for (note in data.notes) notes.insert(note)
        if (clear) deleteAll("calendarItems")
        for (item in data.items) items.insert(item)
    }

    private fun deleteAll(table: String) {
        db.connection.prepareStatement("DELETE FROM $table").use { statement ->
            statement.executeUpdate()
        }
    }
}