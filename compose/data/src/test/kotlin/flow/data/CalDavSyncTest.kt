package flow.data

import java.time.Instant
import java.util.Base64
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import uniffi.flow_core.calendarQueryBody

/**
 * The CalDAV sync port tests. The REPORT parsing runs inside the Rust core
 * through JNA, so the tests need the native library: the data module's
 * Gradle file only wires the Kotlin dependency (nothing else was allowed),
 * so the init block points JNA at the same debug build rustBridge's tests
 * use. Gradle runs the tests with `compose/data` as the working directory.
 */
class CalDavSyncTest {

    init {
        if (System.getProperty("jna.library.path").isNullOrEmpty()) {
            System.setProperty("jna.library.path", "../../rust/target/debug")
        }
    }

    // The golden iCal from `rust/flow_core/tests/golden_sync.ics`: one
    // repeating VEVENT and one VTODO.
    private val goldenIcal = """
BEGIN:VCALENDAR
VERSION:2.0
X-WR-CALNAME:Work
BEGIN:VEVENT
SUMMARY:Team meeting
DESCRIPTION:Weekly 
  sync
LOCATION:Room 1
DTSTART:20261224T100000Z
DTEND:20261224T110000Z
RRULE:FREQ=WEEKLY;BYDAY=TH
STATUS:CONFIRMED
EXDATE:20270101T100000Z
END:VEVENT
BEGIN:VTODO
SUMMARY:Write report
STATUS:IN-PROCESS
PRIORITY:3
END:VTODO
END:VCALENDAR
""".trimIndent()

    /**
     * The REPORT shape the Dart walk and `report.rs` expect: a
     * `multistatus` root with `response` children holding `href`, and a
     * `propstat/prop` with `getetag` and `calendar-data`.
     */
    private fun reportXml(ical: String) = """
<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:" xmlns:C="urn:ietf:params:xml:ns:caldav">
  <D:response>
    <D:href>/cal/work.ics</D:href>
    <D:propstat>
      <D:prop>
        <D:getetag>"W/123"</D:getetag>
        <C:calendar-data>$ical</C:calendar-data>
      </D:prop>
      <D:status>HTTP/1.1 200 OK</D:status>
    </D:propstat>
  </D:response>
</D:multistatus>
""".trimIndent()

    private fun newDb(): FlowDatabase = FlowDatabase.open(
        java.nio.file.Files.createTempDirectory("flow-caldav")
            .resolve("flow.db").toAbsolutePath().toString(),
    )

    private fun newQueue(): RequestQueueStore = RequestQueueStore(
        java.nio.file.Files.createTempDirectory("flow-caldav-queue")
            .resolve("requests.db").toAbsolutePath().toString(),
    )

    private fun request(
        method: String = "PUT",
        path: String = "/calendars/home/work.ics",
        body: String = "body",
    ) = APIRequest(
        method = method,
        authority = "https://example.com",
        path = path,
        headers = mapOf("Authorization" to "Basic abc"),
        body = body,
    )

    /** Records every call and replays canned results in order. */
    private class FakeSender(vararg val results: HttpResult) : HttpSender {
        data class SentCall(
            val method: String,
            val url: String,
            val headers: Map<String, String>,
            val body: String?,
        )

        val calls = mutableListOf<SentCall>()
        private var index = 0

        override fun send(
            method: String,
            url: String,
            headers: Map<String, String>,
            body: String?,
        ): HttpResult {
            calls.add(SentCall(method, url, headers.toMap(), body))
            return results[index++].also {
                if (index >= results.size) index = results.size - 1
            }
        }
    }

    @Test
    fun mapReportToCachedDataMapsTheGoldenReport() {
        val data = mapReportToCachedData(reportXml(goldenIcal))

        assertEquals(1, data.events.size)
        assertEquals(1, data.notebooks.size)
        assertEquals(1, data.items.size)
        assertEquals(1, data.notes.size)

        val event = data.events.single()
        val notebook = data.notebooks.single()
        assertEquals("work.ics", event.name)
        // The event and its notebook share one id, like the Dart entry loop.
        assertTrue(event.id.contentEquals(notebook.id))
        assertEquals("work.ics", notebook.name)
        assertNotNull(event.extra)
        assertContains(event.extra!!, "\"etag\":\"\\\"W/123\\\"\"")
        assertContains(event.extra!!, "\"path\":\"/cal/work.ics\"")

        val item = data.items.single()
        assertEquals("RepeatingCalendarItem", item.runtimeType)
        assertEquals("Team meeting", item.name)
        // Folded line, unfolded by the Rust core like the golden test.
        assertEquals("Weekly sync", item.description)
        assertEquals("Room 1", item.location)
        assertEquals(event.id, item.eventId)
        // Stored in epoch seconds, like the Dart `SecondsDateTimeMapper`.
        assertEquals(
            Instant.parse("2026-12-24T10:00:00Z").epochSecond,
            item.start,
        )
        assertEquals(Instant.parse("2026-12-24T11:00:00Z").epochSecond, item.end)
        assertEquals("confirmed", item.status)
        assertEquals("weekly", item.repeatType)
        assertEquals(1, item.interval)
        // BYDAY=TH is weekday 4; the Dart mask starts at Monday = 1.
        assertEquals(1 shl (4 - 1), item.variation)
        assertEquals(0, item.count)
        assertNull(item.until)
        assertEquals(
            "[${Instant.parse("2027-01-01T10:00:00Z").epochSecond}]",
            item.exceptions,
        )

        val note = data.notes.single()
        assertEquals("Write report", note.name)
        assertEquals("inProgress", note.status)
        assertEquals(3, note.priority)
        assertTrue(note.notebookId!!.contentEquals(event.id))
        assertEquals(16, note.id.size)
    }

    @Test
    fun aBodyWithoutMultistatusMapsToNothing() {
        val data = mapReportToCachedData("<html></html>")
        assertTrue(data.events.isEmpty())
        assertTrue(data.notebooks.isEmpty())
        assertTrue(data.items.isEmpty())
        assertTrue(data.notes.isEmpty())
    }

    @Test
    fun buildAuthorizationHeadersFollowsTheDartRule() {
        assertEquals(emptyMap(), buildAuthorizationHeaders("", null))
        assertEquals(emptyMap(), buildAuthorizationHeaders("", ""))
        val expected = Base64.getEncoder()
            .encodeToString("user:secret".toByteArray(Charsets.UTF_8))
        assertEquals(
            mapOf("Authorization" to "Basic $expected"),
            buildAuthorizationHeaders("user", "secret"),
        )
        // A null password still authorises when the username is set.
        val noPassword = Base64.getEncoder()
            .encodeToString("user:".toByteArray(Charsets.UTF_8))
        assertEquals(
            mapOf("Authorization" to "Basic $noPassword"),
            buildAuthorizationHeaders("user", null),
        )
    }

    @Test
    fun requestUrlJoinsAuthorityAndPathLikeDart() {
        assertEquals(
            "https://example.com/calendars/home/work.ics",
            requestUrl(request()),
        )
        assertEquals(
            "https://example.com/",
            requestUrl(request(path = "")),
        )
        assertEquals(
            "https://example.com/a",
            requestUrl(
                APIRequest(
                    method = "PUT",
                    authority = "https://example.com/",
                    path = "a",
                ),
            ),
        )
    }

    @Test
    fun failedQueueRowsStayQueuedAndTheExceptionListsThem() {
        val db = newDb()
        val queue = newQueue()
        queue.addRequest(request(path = "/a"))
        val sender = FakeSender(HttpResult(500, null), HttpResult(204, null))
        val client = CalDavSyncClient(
            CalDavStorage("https://example.com/dav", "user"),
            "secret",
            sender,
            queue,
            db,
        )

        // First drain: the send fails with 500, the row stays queued and the
        // exception carries it (like the Dart `RemoteSyncException`).
        val failure = assertFailsWith<SyncFailureException> { client.drainQueue() }
        assertEquals(1, failure.failed.size)
        assertEquals("/a", failure.failed.single().request.path)
        assertEquals(1, queue.getRequests().size)

        // Second drain: the same request now succeeds and is deleted.
        client.drainQueue()
        assertEquals(0, queue.getRequests().size)
    }

    @Test
    fun aSenderThrowingCountsAsAFailedRequest() {
        val db = newDb()
        val queue = newQueue()
        queue.addRequest(request(path = "/a"))
        val sender = object : HttpSender {
            override fun send(
                method: String,
                url: String,
                headers: Map<String, String>,
                body: String?,
            ): HttpResult {
                throw IllegalStateException("offline")
            }
        }
        val client = CalDavSyncClient(
            CalDavStorage("https://example.com/dav", "user"),
            null,
            sender,
            queue,
            db,
        )

        val failure = assertFailsWith<SyncFailureException> { client.drainQueue() }
        assertEquals(1, failure.failed.size)
        assertEquals(1, queue.getRequests().size)
    }

    @Test
    fun synchronizeSendsTheDartReportAndImportsTheRecords() {
        val db = newDb()
        val queue = newQueue()
        val sender = FakeSender(HttpResult(207, reportXml(goldenIcal)))
        val client = CalDavSyncClient(
            CalDavStorage("https://example.com/dav", "user"),
            "secret",
            sender,
            queue,
            db,
        )

        client.synchronize()

        // The REPORT: same url, Depth 1, Basic auth and the Rust query body.
        val call = sender.calls.single()
        assertEquals("REPORT", call.method)
        assertEquals("https://example.com/dav", call.url)
        assertEquals("1", call.headers["Depth"])
        assertEquals("application/xml; charset=utf-8", call.headers["Content-Type"])
        val expected = Base64.getEncoder()
            .encodeToString("user:secret".toByteArray(Charsets.UTF_8))
        assertEquals("Basic $expected", call.headers["Authorization"])
        assertEquals(calendarQueryBody(), call.body)

        // The import landed: events, notebooks, notes and items are stored.
        assertEquals(1, EventRecordRepository(db).all().size)
        assertEquals(1, NotebookRecordRepository(db).all().size)
        assertEquals(1, NoteRecordRepository(db).all().size)
        val item = CalendarItemRecordRepository(db).all().single()
        assertEquals("Team meeting", item.name)
        assertEquals(
            Instant.parse("2026-12-24T10:00:00Z").epochSecond,
            item.start,
        )
        assertEquals("RepeatingCalendarItem", item.runtimeType)
        // The stored event carries the CalDAV provenance in its extra column.
        val event = EventRecordRepository(db).all().single()
        assertNotNull(event.extra)
        assertContains(event.extra!!, "/cal/work.ics")
    }

    @Test
    fun synchronizeThrowsOnANonSuccessReport() {
        val db = newDb()
        val queue = newQueue()
        val sender = FakeSender(HttpResult(500, null))
        val client = CalDavSyncClient(
            CalDavStorage("https://example.com/dav", "user"),
            "secret",
            sender,
            queue,
            db,
        )

        val error = assertFailsWith<IllegalStateException> { client.synchronize() }
        assertContains(error.message!!, "500")
        assertEquals(0, EventRecordRepository(db).all().size)
    }

    @Test
    fun synchronizeSkipsTheImportForAnEmptyReport() {
        val db = newDb()
        val queue = newQueue()
        // A 207 with no usable entries: the Dart `syncDataFromReport` returns
        // null and the import never runs.
        val sender = FakeSender(HttpResult(207, "<D:multistatus></D:multistatus>"))
        val client = CalDavSyncClient(
            CalDavStorage("https://example.com/dav", "user"),
            "secret",
            sender,
            queue,
            db,
        )

        client.synchronize()
        assertEquals(0, EventRecordRepository(db).all().size)
        assertEquals(0, CalendarItemRecordRepository(db).all().size)
    }
}