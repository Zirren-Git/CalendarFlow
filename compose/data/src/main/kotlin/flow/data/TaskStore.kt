package flow.data

import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.OffsetDateTime
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter

/**
 * The kind of school item a task is attached to. Ported from the Dart enum
 * `SchoolLinkKind` in `app/lib/models/school_task.dart`. The wire strings are
 * the Dart enum `.name` values ("none", "lesson", "test"), which the codec
 * maps explicitly so the encoded bytes stay identical to Dart's.
 */
enum class SchoolLinkKind {
    NONE,
    LESSON,
    TEST,
    ;

    internal val wireName: String
        get() = when (this) {
            NONE -> "none"
            LESSON -> "lesson"
            TEST -> "test"
        }
}

/**
 * One preparation task or reminder attached to the school timetable, ported
 * from the Dart `SchoolTask` model in `app/lib/models/school_task.dart`. The
 * fields mirror the Dart model exactly; [dueAt] and [createdAt] are Dart
 * `DateTime?` values rendered with `toIso8601String()` on the Dart side.
 */
data class SchoolTask(
    val id: String,
    val title: String,
    val notes: String = "",
    val dueAt: Instant? = null,
    val done: Boolean = false,
    val linkKind: SchoolLinkKind = SchoolLinkKind.NONE,
    val linkId: String = "",
    val linkTitle: String = "",
    val createdAt: Instant? = null,
)

/**
 * Codec for the stored task list, ported from the Dart `SchoolTask.encodeList`
 * and `SchoolTask.decodeList` statics in
 * `app/lib/models/school_task.dart`.
 *
 * The Dart side is plain `jsonEncode`/`jsonDecode`: a compact JSON array (no
 * whitespace) of flat objects with the keys `id`, `title`, `notes`, `dueAt`,
 * `done`, `linkKind`, `linkId`, `linkTitle` and `createdAt`, in that order.
 * The strings here are assembled by hand in the same key order (like
 * [encodeRequest] in `SyncQueue.kt`) because a `JSONObject` keeps its keys in
 * a hash map and would emit them in an arbitrary order. String escaping comes
 * from [JSONObject.quote], which matches Dart's `jsonEncode` for quotes,
 * backslashes and control characters (the characters that matter here).
 *
 * Decoding mirrors the Dart leniency: a null/empty source decodes to an empty
 * list, input that is not a JSON array decodes to an empty list, and array
 * entries that are not objects â€” or objects with an empty `id` or empty
 * `title` â€” are skipped, exactly like the Dart `fromJson`/`whereType` chain.
 */
object TaskCodec {

    /** Encodes [tasks] to the compact JSON string Dart's `encodeList` writes. */
    fun encode(tasks: List<SchoolTask>): String = buildString {
        append('[')
        tasks.forEachIndexed { index, task ->
            if (index > 0) append(',')
            append(taskToJson(task))
        }
        append(']')
    }

    /**
     * Decodes a stored string back into tasks. Never throws: malformed input
     * (including input that is not an array at all) yields an empty list,
     * like the Dart `decodeList` guarded by `jsonDecode` + `is! List`.
     */
    fun decode(source: String?): List<SchoolTask> {
        if (source.isNullOrEmpty()) return emptyList()
        val decoded = try {
            JSONArray(source)
        } catch (_: Exception) {
            return emptyList()
        }
        val result = mutableListOf<SchoolTask>()
        for (index in 0 until decoded.length()) {
            taskFromJson(decoded.opt(index))?.let(result::add)
        }
        return result
    }

    private fun taskToJson(task: SchoolTask): String = buildString {
        append("{\"id\":").append(JSONObject.quote(task.id))
        append(",\"title\":").append(JSONObject.quote(task.title))
        append(",\"notes\":").append(JSONObject.quote(task.notes))
        append(",\"dueAt\":")
            .append(task.dueAt?.let { JSONObject.quote(formatIso(it)) } ?: "null")
        append(",\"done\":").append(task.done)
        append(",\"linkKind\":").append(JSONObject.quote(task.linkKind.wireName))
        append(",\"linkId\":").append(JSONObject.quote(task.linkId))
        append(",\"linkTitle\":").append(JSONObject.quote(task.linkTitle))
        append(",\"createdAt\":")
            .append(task.createdAt?.let { JSONObject.quote(formatIso(it)) } ?: "null")
        append('}')
    }

    /** Mirrors the Dart `SchoolTask.fromJson` validation and defaults. */
    private fun taskFromJson(value: Any?): SchoolTask? {
        val map = value as? JSONObject ?: return null
        val id = map.opt("id") as? String ?: return null
        val title = map.opt("title") as? String ?: return null
        if (id.isEmpty() || title.isEmpty()) return null
        val linkKind = when (map.opt("linkKind") as? String) {
            "none" -> SchoolLinkKind.NONE
            "lesson" -> SchoolLinkKind.LESSON
            "test" -> SchoolLinkKind.TEST
            else -> SchoolLinkKind.NONE
        }
        return SchoolTask(
            id = id,
            title = title,
            notes = map.opt("notes") as? String ?: "",
            dueAt = parseDate(map.opt("dueAt")),
            done = map.opt("done") == true,
            linkKind = linkKind,
            linkId = map.opt("linkId") as? String ?: "",
            linkTitle = map.opt("linkTitle") as? String ?: "",
            createdAt = parseDate(map.opt("createdAt")),
        )
    }
}

/**
 * Renders [instant] the way Dart's `DateTime.toIso8601String()` renders a UTC
 * `DateTime`: `yyyy-MM-ddTHH:mm:ss` plus a fractional part of 3 digits when
 * the milliseconds are a whole number of millis, 6 digits otherwise, and a
 * trailing `Z`.
 *
 * Simplification worth knowing about: Dart distinguishes local and UTC
 * `DateTime`s, and prints local ones without the `Z` suffix. This port models
 * timestamps as [Instant] (always UTC), so zone-less Dart strings are read as
 * UTC here and gain a `Z` suffix when re-encoded. The instant itself is
 * preserved; only the surface form of a legacy local-time string changes.
 */
internal fun formatIso(instant: Instant): String {
    val local = instant.atZone(ZoneOffset.UTC)
    val base = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss").format(local)
    val micros = instant.nano / 1000
    return buildString {
        append(base)
        when {
            micros == 0 -> Unit
            micros % 1000 == 0 -> append('.').append("%03d".format(micros / 1000))
            else -> append('.').append("%06d".format(micros))
        }
        append('Z')
    }
}

/**
 * Parses a stored date string leniently, the way Dart's `DateTime.tryParse`
 * does: it returns null instead of throwing on anything it cannot read (and
 * on the empty string Dart feeds it for a missing value). Zone-less strings
 * are treated as UTC â€” see the note on [formatIso].
 */
internal fun parseDate(value: Any?): Instant? {
    val text = (value as? String)?.trim() ?: return null
    if (text.isEmpty()) return null
    // Dart also accepts a space instead of the 'T' separator.
    val normalized = text.replaceFirst(' ', 'T')
    return try {
        OffsetDateTime.parse(normalized).toInstant()
    } catch (_: Exception) {
        try {
            LocalDateTime.parse(normalized).toInstant(ZoneOffset.UTC)
        } catch (_: Exception) {
            try {
                LocalDate.parse(normalized).atStartOfDay(ZoneOffset.UTC).toInstant()
            } catch (_: Exception) {
                null
            }
        }
    }
}

/**
 * The preparation-task store, ported from the Dart `TaskCubit` in
 * `app/lib/cubits/task.dart`. On the Dart side the list lives in
 * SharedPreferences under the key `schoolTasks` and every mutation rewrites
 * the whole encoded list; here it lives in a single [file] that is likewise
 * rewritten whole on every save.
 *
 * The sort order mirrors the Dart `_sortTasks`: not-done tasks first, then
 * the soonest due date, then manual tasks without a due date, then title
 * (case-insensitive). A long finished list never pushes the work that is
 * still ahead.
 */
class TaskStore(private val file: java.io.File) {
    private var tasks: List<SchoolTask> = emptyList()
    private var generatedIds = 0

    /**
     * Reads and decodes the whole file. A missing or empty file yields an
     * empty list. When the decoded list is non-empty it is normalized (the
     * Dart cubit constructor sorts on load), and the normalized list is
     * written back only when the sort actually changed it â€” exactly the
     * Dart constructor behaviour.
     */
    fun load(): List<SchoolTask> {
        val loaded = if (file.exists()) TaskCodec.decode(file.readText()) else emptyList()
        if (loaded.isEmpty()) {
            tasks = emptyList()
            return tasks
        }
        val normalized = sortTasks(loaded)
        tasks = normalized
        if (normalized != loaded) save(normalized)
        return tasks
    }

    /** Writes the whole encoded list to [file], mirroring the Dart `_save`. */
    fun save(tasks: List<SchoolTask>) {
        this.tasks = tasks
        file.writeText(TaskCodec.encode(tasks))
    }

    /** Tasks whose work is still open, mirroring the Dart `openTasks`. */
    fun openTasks(): List<SchoolTask> = tasks.filter { !it.done }

    /** Tasks attached to [linkId] and [kind], mirroring the Dart `tasksFor`. */
    fun tasksFor(kind: SchoolLinkKind, linkId: String): List<SchoolTask> {
        if (linkId.isEmpty()) return emptyList()
        return tasks.filter { it.linkKind == kind && it.linkId == linkId }
    }

    /** The task with [id], or null, mirroring the Dart `task(id)`. */
    fun task(id: String): SchoolTask? = tasks.firstOrNull { it.id == id }

    /**
     * Adds [task], mirroring the Dart `addTask`: title, notes and linkId are
     * trimmed, an empty id is replaced by a generated `task-<micros>-<n>` id,
     * and a missing createdAt is stamped with the current time. The stored
     * (and returned) task is inserted into the sorted list and the whole list
     * is saved.
     */
    fun addTask(task: SchoolTask): SchoolTask {
        val trimmedTitle = task.title.trim()
        val trimmedNotes = task.notes.trim()
        val trimmedLinkId = task.linkId.trim()
        val id = if (task.id.isEmpty()) createId() else task.id
        val newTask = task.copy(
            id = id,
            title = trimmedTitle,
            notes = trimmedNotes,
            linkId = trimmedLinkId,
            createdAt = task.createdAt ?: Instant.now(),
        )
        save(sortTasks(tasks + newTask))
        return newTask
    }

    /**
     * Replaces the task with the same id, mirroring the Dart `updateTask`:
     * the incoming copy is trimmed, then the list is re-sorted and saved.
     */
    fun updateTask(task: SchoolTask) {
        val updated = task.copy(
            title = task.title.trim(),
            notes = task.notes.trim(),
            linkId = task.linkId.trim(),
        )
        save(sortTasks(tasks.map { existing -> if (existing.id == task.id) updated else existing }))
    }

    /** Flips the done flag, mirroring the Dart `toggleTask`. */
    fun toggleTask(id: String) {
        val task = task(id) ?: return
        updateTask(task.copy(done = !task.done))
    }

    /**
     * Removes the task with [id], mirroring the Dart `removeTask`. Returns
     * whether anything was removed; when no task has the id the Dart cubit
     * returns without saving, and so does this.
     */
    fun removeTask(id: String): Boolean {
        if (tasks.all { it.id != id }) return false
        save(tasks.filter { it.id != id })
        return true
    }

    /**
     * Drops every done task, mirroring the Dart `clearCompleted`. When no
     * task is done nothing is written, like the Dart early return.
     */
    fun clearCompleted() {
        if (tasks.all { !it.done }) return
        save(tasks.filter { !it.done })
    }

    /**
     * Replaces the whole list with [tasks] (sorted) and saves, mirroring the
     * Dart `restoreTasks` used by the settings backup/restore flow.
     */
    fun restoreTasks(tasks: List<SchoolTask>) {
        save(sortTasks(tasks))
    }

    /**
     * The Dart `_sortTasks` comparator: not-done first, soonest due next,
     * tasks without a due date after dated ones, then lower-cased title.
     */
    private fun sortTasks(input: List<SchoolTask>): List<SchoolTask> {
        val sorted = input.toMutableList()
        sorted.sortWith { left, right ->
            val doneComparison = left.done.compareTo(right.done)
            if (doneComparison != 0) return@sortWith doneComparison
            val leftDue = left.dueAt
            val rightDue = right.dueAt
            if (leftDue != null && rightDue != null) {
                val due = leftDue.compareTo(rightDue)
                if (due != 0) return@sortWith due
            } else if (leftDue != null) {
                return@sortWith -1
            } else if (rightDue != null) {
                return@sortWith 1
            }
            left.title.lowercase().compareTo(right.title.lowercase())
        }
        return sorted
    }

    /**
     * Mirrors the Dart `_createId`: `task-<microsecondsSinceEpoch>-<counter>`.
     * The counter is per-store-instance, exactly like the cubit's field.
     */
    private fun createId(): String {
        generatedIds += 1
        val now = Instant.now()
        val micros = now.epochSecond * 1_000_000L + now.nano / 1_000
        return "task-$micros-$generatedIds"
    }
}