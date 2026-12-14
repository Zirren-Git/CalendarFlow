package dev.flux.flow.widgets

import org.json.JSONObject

/**
 * One entry on the home screen, whichever widget shows it.
 *
 * This is the Dart [WidgetEntry] on the other side of the boundary, so it
 * holds the same fields and reads the same keys.
 */
data class WidgetEntry(
    val title: String,
    val start: Long,
    val end: Long?,
    val location: String,
    val kind: String,
    val color: String?,
    val subtitle: String
) {
    val hasEnd: Boolean get() = end != null

    /** The instant this entry stops being current, or its start if it has none. */
    val effectiveEnd: Long get() = end ?: start

    companion object {
        fun fromJson(json: JSONObject): WidgetEntry? {
            if (!json.has("start")) return null
            return WidgetEntry(
                title = json.optString("title"),
                start = json.getLong("start"),
                end = if (json.isNull("end")) null else json.optLong("end"),
                location = json.optString("location"),
                kind = json.optString("kind", "event"),
                color = if (json.isNull("color")) null else json.optString("color"),
                subtitle = json.optString("subtitle")
            )
        }
    }
}

/** Everything one snapshot can offer. */
data class WidgetData(
    val generatedAt: Long,
    val nextEvent: WidgetEntry?,
    val nextLesson: WidgetEntry?,
    val nextTest: WidgetEntry?,
    val nextAlarm: WidgetEntry?,
    val todayEvents: List<WidgetEntry>,
    val todayLessons: List<WidgetEntry>,
    val upcomingTests: List<WidgetEntry>,
    val upcomingTasks: List<WidgetEntry>,
    val freePeriods: List<WidgetEntry>
) {
    val isEmpty: Boolean
        get() = nextEvent == null && nextLesson == null && nextTest == null &&
            nextAlarm == null && todayEvents.isEmpty() && todayLessons.isEmpty() &&
            upcomingTests.isEmpty() && upcomingTasks.isEmpty() &&
            freePeriods.isEmpty()

    companion object {
        fun parse(source: String): WidgetData? = try {
            val json = JSONObject(source)
            WidgetData(
                generatedAt = json.optLong("generatedAt"),
                nextEvent = json.optJSONObject("nextEvent")?.let { WidgetEntry.fromJson(it) },
                nextLesson = json.optJSONObject("nextLesson")?.let { WidgetEntry.fromJson(it) },
                nextTest = json.optJSONObject("nextTest")?.let { WidgetEntry.fromJson(it) },
                nextAlarm = json.optJSONObject("nextAlarm")?.let { WidgetEntry.fromJson(it) },
                todayEvents = entries(json, "todayEvents"),
                todayLessons = entries(json, "todayLessons"),
                upcomingTests = entries(json, "upcomingTests"),
                upcomingTasks = entries(json, "upcomingTasks"),
                freePeriods = entries(json, "freePeriods")
            )
        } catch (error: Exception) {
            // The snapshot is a cache, so a truncated file is not an error: the
            // widgets simply show their empty state.
            null
        }

        private fun entries(json: JSONObject, key: String): List<WidgetEntry> {
            val array = json.optJSONArray(key) ?: return emptyList()
            return (0 until array.length()).mapNotNull { index ->
                array.optJSONObject(index)?.let { WidgetEntry.fromJson(it) }
            }
        }
    }
}