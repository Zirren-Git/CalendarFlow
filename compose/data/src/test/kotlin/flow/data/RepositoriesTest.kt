package flow.data

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class RepositoriesTest {
    private fun openDb() = FlowDatabase.open(
        java.nio.file.Files.createTempDirectory("flow-repo")
            .resolve("flow.db").toAbsolutePath().toString(),
    )

    @Test
    fun recordIdsAreSixteenUniqueBytes() {
        val ids = (1..100).map { RecordIds.newId() }
        assertTrue(ids.all { it.size == 16 })
        assertEquals(100, ids.map { it.joinToString("") }.toSet().size)
    }

    @Test
    fun eventsRoundTrip() {
        openDb().use { db ->
            val events = EventRecordRepository(db)
            val id = RecordIds.newId()
            events.insert(
                EventRecord(
                    id = id,
                    name = "Team meeting",
                    description = "Weekly sync",
                    location = "Room 1",
                    extra = "{}",
                ),
            )
            val loaded = events.get(id)
            assertNotNull(loaded)
            assertEquals("Team meeting", loaded.name)
            assertEquals("Weekly sync", loaded.description)
            assertEquals("Room 1", loaded.location)
            assertEquals("{}", loaded.extra)
            assertNull(loaded.parentId)
            assertTrue(loaded.blocked)

            events.update(loaded.copy(name = "Moved", blocked = false))
            val updated = events.get(id)
            assertNotNull(updated)
            assertEquals("Moved", updated.name)
            assertEquals(false, updated.blocked)

            events.delete(id)
            assertNull(events.get(id))
        }
    }

    @Test
    fun calendarItemsRoundTripAndFilterByEvent() {
        openDb().use { db ->
            val events = EventRecordRepository(db)
            val items = CalendarItemRecordRepository(db)
            val eventId = RecordIds.newId()
            events.insert(EventRecord(id = eventId, name = "Sprint"))

            val first = RecordIds.newId()
            val second = RecordIds.newId()
            items.insert(
                CalendarItemRecord(
                    id = first,
                    name = "Standup",
                    eventId = eventId,
                    start = 1000L,
                    end = 2000L,
                    category = "lesson",
                    color = "#1A2B3C",
                ),
            )
            items.insert(
                CalendarItemRecord(
                    id = second,
                    name = "Loose",
                    start = 500L,
                ),
            )

            val loaded = items.get(first)
            assertNotNull(loaded)
            assertEquals("Standup", loaded.name)
            assertEquals(eventId.toList(), loaded.eventId!!.toList())
            assertEquals(1000L, loaded.start)
            assertEquals("lesson", loaded.category)
            assertEquals("#1A2B3C", loaded.color)
            assertEquals("none", items.get(second)!!.category)
            assertNull(items.get(second)!!.eventId)

            assertEquals(listOf(first.toList()), items.forEvent(eventId).map { it.id.toList() })
            assertEquals(2, items.all().size)
        }
    }

    @Test
    fun provenanceUpsertsAndFilters() {
        openDb().use { db ->
            val items = CalendarItemRecordRepository(db)
            val provenance = ProvenanceRepository(db)
            val itemId = RecordIds.newId()
            items.insert(CalendarItemRecord(id = itemId, name = "Test A"))
            items.insert(CalendarItemRecord(id = RecordIds.newId(), name = "Test B"))

            provenance.upsert(
                ProvenanceRecord(itemId, "gtc", "scope-1", "up-1", "{}"),
            )
            provenance.upsert(
                ProvenanceRecord(itemId, "gtc", "scope-1", "up-1b", null),
            )

            val rows = provenance.findBySource("gtc")
            assertEquals(1, rows.size)
            assertEquals("up-1b", rows.single().upstreamId)
            assertNull(rows.single().snapshot)
            assertEquals(emptyList(), provenance.findBySource("skola24"))

            provenance.delete(itemId)
            assertEquals(emptyList(), provenance.findBySource("gtc"))
        }
    }
}
