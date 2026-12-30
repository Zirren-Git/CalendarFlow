package flow.data

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SyncQueueTest {
    private fun newStore(): RequestQueueStore = RequestQueueStore(
        java.nio.file.Files.createTempDirectory("flow-queue")
            .resolve("requests.db").toAbsolutePath().toString(),
    )

    private fun request(
        method: String = "PUT",
        path: String = "/calendars/home",
        body: String = "body",
    ) = APIRequest(
        method = method,
        authority = "https://example.com",
        path = path,
        headers = mapOf("Authorization" to "Basic abc"),
        body = body,
    )

    @Test
    fun emptyQueueReturnsEmptyList() {
        newStore().use { store ->
            assertEquals(emptyList(), store.getRequests())
        }
    }

    @Test
    fun addThenGetKeepsInsertionOrder() {
        newStore().use { store ->
            // A small gap between inserts keeps the `created` milliseconds
            // distinct, the same way the Dart queue behaves in practice.
            val ids = listOf(
                store.addRequest(request(path = "/a")),
                Thread.sleep(2).let { store.addRequest(request(path = "/b")) },
                Thread.sleep(2).let { store.addRequest(request(path = "/c")) },
            )
            val queued = store.getRequests()
            assertEquals(3, queued.size)
            assertEquals(listOf("/a", "/b", "/c"), queued.map { it.request.path })
            assertEquals(ids, queued.map { it.source })

            val first = queued[0].request
            assertEquals("PUT", first.method)
            assertEquals("https://example.com", first.authority)
            assertEquals("body", first.body)
            assertEquals(mapOf("Authorization" to "Basic abc"), first.headers)
            assertEquals(-1, first.id)
        }
    }

    @Test
    fun deleteRemovesOnlyTheGivenRow() {
        newStore().use { store ->
            val first = store.addRequest(request(path = "/a"))
            Thread.sleep(2)
            val second = store.addRequest(request(path = "/b"))

            assertTrue(store.deleteRequest(first))
            assertFalse(store.deleteRequest(first))

            val queued = store.getRequests()
            assertEquals(1, queued.size)
            assertEquals(second, queued.single().source)
            assertEquals("/b", queued.single().request.path)
        }
    }

    @Test
    fun queueSurvivesReopen() {
        val path = java.nio.file.Files.createTempDirectory("flow-queue")
            .resolve("requests.db").toAbsolutePath().toString()
        RequestQueueStore(path).use { store ->
            store.addRequest(request(path = "/a"))
            Thread.sleep(2)
            store.addRequest(request(method = "DELETE", path = "/b"))
        }
        RequestQueueStore(path).use { store ->
            val queued = store.getRequests()
            assertEquals(2, queued.size)
            assertEquals(listOf("/a", "/b"), queued.map { it.request.path })
            assertEquals(listOf("PUT", "DELETE"), queued.map { it.request.method })
        }
    }

    @Test
    fun sameRequestCanBeQueuedTwice() {
        // The Dart side has no dedupe: a failed send queues the request again.
        newStore().use { store ->
            val copy = request(path = "/a")
            store.addRequest(copy)
            Thread.sleep(2)
            store.addRequest(copy)
            assertEquals(2, store.getRequests().size)
        }
    }
    @Test
    fun storedDataMatchesDartJsonEncodeShape() {
        // The exact string Dart's jsonEncode (via the dart_mappable
        // generated mapper) would write for the default `request()`:
        // keys in declaration order, no whitespace, headers nested.
        val expected =
            """{"id":-1,"method":"PUT","authority":"https://example.com",""" +
                """"path":"/calendars/home","headers":{"Authorization":"Basic abc"},""" +
                """"body":"body"}"""
        val dbPath = java.nio.file.Files.createTempDirectory("flow-queue")
            .resolve("requests.db").toAbsolutePath().toString()
        RequestQueueStore(dbPath).use { store ->
            store.addRequest(request())
        }
        // No public accessor exposes the raw `data` column, so read it
        // straight from SQLite.
        java.sql.DriverManager.getConnection("jdbc:sqlite:$dbPath").use { connection ->
            val statement = connection.createStatement()
            val rows = statement.executeQuery("SELECT data FROM request")
            try {
                assertTrue(rows.next())
                assertEquals(expected, rows.getString("data"))
            } finally {
                rows.close()
                statement.close()
            }
        }
    }
}