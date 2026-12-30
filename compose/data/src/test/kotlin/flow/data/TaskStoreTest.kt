package flow.data

import java.nio.file.Files
import java.time.Instant
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class TaskStoreTest {
    private fun tempFile(name: String = "school-tasks.json") =
        Files.createTempDirectory("flow-tasks").resolve(name).toFile()

    @Test
    fun codecRoundTripReturnsTheSameList() {
        val tasks = listOf(
            SchoolTask(
                id = "a",
                // Quotes, a newline, a tab and a backslash: the characters
                // Dart's jsonEncode escapes and that JSONObject.quote must
                // escape identically.
                title = "Say \"hi\"\nback",
                notes = "tab\there \\ done",
                dueAt = null,
                done = false,
                linkKind = SchoolLinkKind.NONE,
                linkId = "",
                linkTitle = "",
                createdAt = Instant.parse("2024-01-02T03:04:05.123456Z"),
            ),
            SchoolTask(
                id = "b",
                title = "Åäö",
                notes = "",
                dueAt = Instant.parse("2024-05-01T00:00:00Z"),
                done = true,
                linkKind = SchoolLinkKind.TEST,
                linkId = "t-9",
                linkTitle = "Physics test",
                createdAt = null,
            ),
        )
        val encoded = TaskCodec.encode(tasks)
        assertEquals(tasks, TaskCodec.decode(encoded))
    }

    @Test
    fun encodeProducesTheExactDartJsonEncodeString() {
        val task = SchoolTask(
            id = "t1",
            title = "Math",
            notes = "chapter 4",
            dueAt = Instant.parse("2024-05-01T12:34:56.789Z"),
            done = true,
            linkKind = SchoolLinkKind.LESSON,
            linkId = "abc",
            linkTitle = "Math 5",
            createdAt = null,
        )
        // Hard-coded from the Dart format in app/lib/models/school_task.dart:
        // jsonEncode of toJson() maps - compact, keys in declaration order,
        // ISO-8601 timestamps, enum .name for linkKind, null for missing
        // dates.
        val dartLiteral =
            "[{\"id\":\"t1\",\"title\":\"Math\",\"notes\":\"chapter 4\"," +
            "\"dueAt\":\"2024-05-01T12:34:56.789Z\",\"done\":true," +
            "\"linkKind\":\"lesson\",\"linkId\":\"abc\",\"linkTitle\":\"Math 5\"," +
            "\"createdAt\":null}]"
        assertEquals(dartLiteral, TaskCodec.encode(listOf(task)))
        assertEquals(listOf(task), TaskCodec.decode(dartLiteral))
    }

    @Test
    fun emptyInputDecodesToEmptyList() {
        assertEquals(emptyList(), TaskCodec.decode(""))
        assertEquals(emptyList(), TaskCodec.decode(null))
        assertEquals("[]", TaskCodec.encode(emptyList()))
        assertEquals(emptyList(), TaskCodec.decode("[]"))
    }

    @Test
    fun malformedInputDecodesToEmptyListWithoutThrowing() {
        // Not JSON at all.
        assertEquals(emptyList(), TaskCodec.decode("not json at all"))
        // Valid JSON but not an array - the Dart "decoded is! List" branch.
        assertEquals(emptyList(), TaskCodec.decode("{\"id\":\"a\"}"))
        assertEquals(emptyList(), TaskCodec.decode("null"))
        // Array whose entries are not task objects.
        assertEquals(emptyList(), TaskCodec.decode("[1, 2, 3]"))
        // Empty id or empty title entries are skipped, as in Dart fromJson.
        assertEquals(emptyList(), TaskCodec.decode("[{\"id\":\"\",\"title\":\"x\"}]"))
        assertEquals(emptyList(), TaskCodec.decode("[{\"id\":\"a\",\"title\":\"\"}]"))
        // Valid entries survive next to invalid ones.
        val mixed = TaskCodec.decode(
            "[{\"id\":\"a\",\"title\":\"A\"},{\"nope\":1},{\"id\":\"b\",\"title\":\"B\"}]",
        )
        assertEquals(listOf("a", "b"), mixed.map { it.id })
    }

    @Test
    fun unparseableDatesBecomeNullLikeDartTryParse() {
        val decoded = TaskCodec.decode(
            "[{\"id\":\"a\",\"title\":\"A\",\"dueAt\":\"not a date\",\"createdAt\":\"\"}]",
        )
        assertEquals(1, decoded.size)
        assertNull(decoded[0].dueAt)
        assertNull(decoded[0].createdAt)
        // A missing dueAt key simply stays null.
        val missing = TaskCodec.decode("[{\"id\":\"a\",\"title\":\"A\"}]")
        assertNull(missing[0].dueAt)
        assertNull(missing[0].createdAt)
        assertEquals("", missing[0].notes)
        assertEquals(SchoolLinkKind.NONE, missing[0].linkKind)
    }

    @Test
    fun storePersistsThroughTheFile() {
        val file = tempFile()
        val store = TaskStore(file)
        // Missing file: an empty list, like the Dart constructor on a fresh
        // install with no "schoolTasks" preference.
        assertTrue(store.load().isEmpty())

        val added = store.addTask(
            SchoolTask(id = "", title = "  Bio homework  ", notes = " pages 3-9 "),
        )
        // addTask trims like the Dart cubit and stamps a createdAt.
        assertEquals("Bio homework", added.title)
        assertEquals("pages 3-9", added.notes)
        assertNotNull(added.createdAt)
        assertTrue(added.id.isNotEmpty())
        assertTrue(file.exists())

        // A second store on the same file sees exactly what was written.
        val reopened = TaskStore(file)
        val loaded = reopened.load()
        assertEquals(1, loaded.size)
        assertEquals(added.copy(createdAt = added.createdAt?.truncatedTo(java.time.temporal.ChronoUnit.MICROS)), loaded[0])

        // Toggle marks done, clearCompleted drops it, and the file follows.
        reopened.toggleTask(added.id)
        assertTrue(reopened.task(added.id)?.done == true)
        reopened.clearCompleted()
        assertTrue(reopened.load().isEmpty())
        assertEquals("[]", file.readText())
    }

    @Test
    fun storeSortsAndRemovesLikeTheCubit() {
        val store = TaskStore(tempFile())
        store.load()
        store.addTask(
            SchoolTask(id = "late", title = "Late task", dueAt = Instant.parse("2024-06-01T08:00:00Z")),
        )
        store.addTask(SchoolTask(id = "early", title = "Early task", dueAt = Instant.parse("2024-05-01T08:00:00Z")))
        store.addTask(SchoolTask(id = "someday", title = "No due date"))
        // Not-done first, soonest due next, undated after dated.
        assertEquals(listOf("early", "late", "someday"), store.load().map { it.id })

        assertTrue(store.removeTask("early"))
        assertFalse(store.removeTask("early"))
        assertEquals(listOf("late", "someday"), store.load().map { it.id })
    }
}
