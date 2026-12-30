package flow.data

import java.security.SecureRandom

/**
 * The record entities, ported from the Dart `flow_api` models. Only the
 * fields the database stores live here; formatting, syncing and UI rules
 * stay out of this module.
 *
 * Ids are the 16-byte blobs the Dart side writes. [RecordIds.newId] mirrors
 * `createUniqueUint8List`: eight little-endian milliseconds, then eight
 * random bytes.
 */
object RecordIds {
    private val random = SecureRandom()

    /** A fresh unique 16-byte id, in the same shape the Dart code makes. */
    fun newId(): ByteArray {
        val bytes = ByteArray(16)
        var value = System.currentTimeMillis()
        for (index in 0 until 8) {
            bytes[index] = (value and 0xff).toByte()
            value = value shr 8
        }
        val tail = ByteArray(8)
        random.nextBytes(tail)
        tail.copyInto(bytes, 8)
        return bytes
    }

    /** Hex form for logs and tests; not stored. */
    fun toHex(id: ByteArray?): String? =
        id?.joinToString("") { byte -> "%02x".format(byte) }
}

/** One event: the group a calendar item can point at. */
data class EventRecord(
    val id: ByteArray,
    val parentId: ByteArray? = null,
    val blocked: Boolean = true,
    val name: String = "",
    val description: String = "",
    val location: String = "",
    val extra: String? = null,
) {
    override fun equals(other: Any?): Boolean =
        other is EventRecord && id.contentEquals(other.id)
    override fun hashCode(): Int = id.contentHashCode()
}

/** One calendar item, fixed or repeating, the core record of the app. */
data class CalendarItemRecord(
    val id: ByteArray,
    val runtimeType: String = "FixedCalendarItem",
    val name: String = "",
    val description: String = "",
    val location: String = "",
    val eventId: ByteArray? = null,
    val start: Long? = null,
    val end: Long? = null,
    val status: String = "confirmed",
    val category: String = "none",
    val color: String? = null,
    val repeatType: String = "daily",
    val interval: Int = 1,
    val variation: Int = 0,
    val count: Int = 0,
    val until: Long? = null,
    val exceptions: String? = null,
) {
    override fun equals(other: Any?): Boolean =
        other is CalendarItemRecord && id.contentEquals(other.id)
    override fun hashCode(): Int = id.contentHashCode()
}

/** One provenance row: which import installed an item, and its upstream id. */
data class ProvenanceRecord(
    val itemId: ByteArray,
    val source: String,
    val scope: String,
    val upstreamId: String,
    val snapshot: String? = null,
) {
    override fun equals(other: Any?): Boolean =
        other is ProvenanceRecord && itemId.contentEquals(other.itemId)
    override fun hashCode(): Int = itemId.contentHashCode()
}
