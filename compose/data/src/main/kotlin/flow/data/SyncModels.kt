package flow.data

import java.util.Base64

/**
 * The remote storage definitions, ported from the Dart `RemoteStorage`
 * sealed class. One entry per configured account or calendar source.
 * JSON (de)serialization for the settings store arrives with that port;
 * the identity rules here are the ones the Dart code uses.
 */
sealed class RemoteStorage {
    abstract val url: String
    abstract val username: String
    open val name: String = ""

    /** True for sources that only publish data and never accept writes. */
    open val isReadOnly: Boolean get() = false

    /** The stable identity key: `username@url`. */
    open val identifier: String get() = "$username@$url"

    /** The filename the settings store the account under. */
    fun toFilename(): String =
        Base64.getUrlEncoder().encodeToString(identifier.toByteArray())

    /** What the UI shows: the chosen name, else user@host, else host. */
    open val displayName: String
        get() {
            val host = url.substringAfter("://").substringBefore('/')
            return when {
                name.trim().isNotEmpty() -> name.trim()
                username.isEmpty() -> host
                else -> "$username@$host"
            }
        }
}

class CalDavStorage(
    override val url: String,
    override val username: String,
    override val name: String = "",
) : RemoteStorage()

class ICalStorage(
    override val url: String,
    override val username: String,
    override val name: String = "",
) : RemoteStorage() {
    override val isReadOnly: Boolean = true
}

class WebDavStorage(
    override val url: String,
    override val username: String,
    override val name: String = "",
) : RemoteStorage()

class SiaStorage(
    override val url: String,
    override val username: String,
    override val name: String = "",
) : RemoteStorage()

/**
 * The device's own calendar store. The identifier encodes the chosen
 * calendar ids, sorted, so the same selection maps to the same identity.
 */
class DeviceCalendarStorage(
    override val url: String = "device://calendar",
    override val username: String = "",
    val calendarIds: List<String> = emptyList(),
    override val name: String = "",
) : RemoteStorage() {
    override val identifier: String
        get() {
            if (calendarIds.isEmpty()) return "device-calendar"
            val sorted = calendarIds.toSet().sorted()
            val selection = Base64.getUrlEncoder()
                .encodeToString(jsonArray(sorted).toByteArray())
            return "device-calendar:$selection"
        }

    override val displayName: String get() = if (name.isEmpty()) "Device calendar" else name
}

/** A minimal JSON array of strings, matching Dart's `jsonEncode` output. */
internal fun jsonArray(values: List<String>): String =
    values.joinToString(",", "[", "]") { jsonQuote(it) }

internal fun jsonQuote(value: String): String {
    val builder = StringBuilder("\"")
    for (char in value) {
        when (char) {
            '"' -> builder.append("\\\"")
            '\\' -> builder.append("\\\\")
            '\n' -> builder.append("\\n")
            '\r' -> builder.append("\\r")
            '\t' -> builder.append("\\t")
            else -> builder.append(char)
        }
    }
    return builder.append('"').toString()
}

/**
 * One batch of records an import delivered, ported from the Dart
 * `CachedData`. `concat` merges two batches: the newer `lastUpdated` wins,
 * and records already present are not added twice.
 */
data class CachedData(
    val lastUpdated: Long? = null,
    val events: List<EventRecord> = emptyList(),
    val notebooks: List<NotebookRecord> = emptyList(),
    val items: List<CalendarItemRecord> = emptyList(),
    val notes: List<NoteRecord> = emptyList(),
) {
    fun concat(other: CachedData): CachedData = CachedData(
        lastUpdated = other.lastUpdated ?: lastUpdated,
        events = events + other.events.filterNot { known ->
            events.any { it.id.contentEquals(known.id) }
        },
        notebooks = notebooks + other.notebooks.filterNot { known ->
            notebooks.any { it.id.contentEquals(known.id) }
        },
        items = items + other.items.filterNot { known ->
            items.any { it.id.contentEquals(known.id) }
        },
        notes = notes + other.notes.filterNot { known ->
            notes.any { it.id.contentEquals(known.id) }
        },
    )
}
