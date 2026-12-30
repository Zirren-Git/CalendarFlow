package flow.data

import java.util.Base64
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class SyncModelsTest {
    @Test
    fun identifiersMatchTheDartRules() {
        val caldav = CalDavStorage("https://dav.example.test/user/", "ada")
        assertEquals("ada@https://dav.example.test/user/", caldav.identifier)
        assertEquals("ada@dav.example.test", caldav.displayName)
        val expected = Base64.getUrlEncoder().encodeToString(caldav.identifier.toByteArray())
        assertEquals(expected, caldav.toFilename())
        assertTrue(!caldav.isReadOnly)
        assertTrue(ICalStorage("https://example.test/a.ics", "").isReadOnly)
    }

    @Test
    fun deviceCalendarIdentityFollowsTheSelection() {
        assertEquals("device-calendar", DeviceCalendarStorage().identifier)
        val first = DeviceCalendarStorage(calendarIds = listOf("b", "a", "b"))
        val second = DeviceCalendarStorage(calendarIds = listOf("a", "b"))
        assertEquals(first.identifier, second.identifier)
        assertTrue(first.identifier.startsWith("device-calendar:"))
        assertEquals("Device calendar", first.displayName)
    }

    @Test
    fun concatMergesWithoutDuplicates() {
        val shared = EventRecord(RecordIds.newId(), name = "same")
        val unique = EventRecord(RecordIds.newId(), name = "new")
        val first = CachedData(100L, listOf(shared))
        val merged = first.concat(CachedData(200L, listOf(shared, unique)))
        assertEquals(200L, merged.lastUpdated)
        assertEquals(2, merged.events.size)
        assertEquals("new", merged.events.last().name)
    }
}
