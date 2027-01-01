package flow.alarms

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

private val json = Json {
    ignoreUnknownKeys = true
    prettyPrint = true
}

/// One alarm reminder, ported from the Dart `Alarm` class.
///
/// Field names and shapes mirror the Dart model one-for-one, including the
/// epoch-milliseconds encoding of `date` that `dart_mappable` produces, so a
/// stored alarm reads the same in both apps.
@Serializable
data class Alarm(
    val id: String = "",
    val notificationId: Int = 0,
    /// When the alarm rings, as epoch milliseconds.
    val date: Long = 0L,
    val title: String = "",
    val description: String = "",
    val isActive: Boolean = true,
    /// Base64 identifier of the calendar item this alarm belongs to, or null
    /// for a standalone alarm.
    val eventId: String? = null,
    /// Minutes before the event start, when the alarm was created from an
    /// offset. Kept for display only; [date] is the source of truth.
    val offsetMinutes: Int? = null,
    /// Snooze length used to postpone this alarm, in minutes.
    val snoozeMinutes: Int = 10,
)

/// Reads and writes the alarm list as a JSON file, the desktop stand-in for
/// the Dart `SharedPreferences` string list under the `alarms` key.
///
/// There is no notification scheduling here: the Dart app schedules through
/// `flutter_local_notifications`, which is Android-only. Alarms are stored,
/// listed and snoozed like Dart does; the OS scheduling arrives with the
/// platform integration phase.
class AlarmStore(private val file: File) {
    private var generatedIds = 0

    /// Loads and normalizes the stored alarms. A damaged file is treated as an
    /// empty list rather than an error, mirroring the Dart cubit's tolerance.
    fun load(): List<Alarm> {
        if (!file.exists()) return emptyList()
        val alarms = try {
            json.decodeFromString<List<Alarm>>(file.readText())
        } catch (_: Exception) {
            return emptyList()
        }
        return normalizeAlarms(alarms)
    }

    fun save(alarms: List<Alarm>) {
        try {
            file.parentFile?.mkdirs()
            file.writeText(json.encodeToString(alarms))
        } catch (_: Exception) {
        }
    }

    /// Mirrors the Dart `_normalizeAlarms`: every alarm gets a unique id and a
    /// unique positive notification id, because the notification id doubles as
    /// the cancellation handle on Android.
    fun normalizeAlarms(alarms: List<Alarm>): List<Alarm> {
        val usedNotificationIds = mutableSetOf<Int>()
        return alarms.map { alarm ->
            val normalized = normalizeAlarm(alarm, usedNotificationIds)
            usedNotificationIds.add(normalized.notificationId)
            normalized
        }
    }

    private fun normalizeAlarm(
        alarm: Alarm,
        usedNotificationIds: Set<Int>,
    ): Alarm {
        val id = if (alarm.id.isEmpty()) createAlarmId() else alarm.id
        val notificationId = if (alarm.notificationId <= 0 ||
            usedNotificationIds.contains(alarm.notificationId)
        ) {
            createNotificationId(usedNotificationIds)
        } else {
            alarm.notificationId
        }
        return alarm.copy(id = id, notificationId = notificationId)
    }

    private fun createAlarmId(): String {
        generatedIds += 1
        return "alarm-" + System.currentTimeMillis() * 1000 + "-" + generatedIds
    }

    private fun createNotificationId(usedNotificationIds: Set<Int>): Int {
        var notificationId = (System.currentTimeMillis() * 1000).toInt() and 0x7fffffff
        while (notificationId <= 0 || usedNotificationIds.contains(notificationId)) {
            notificationId = (notificationId + 1) and 0x7fffffff
        }
        return notificationId
    }

    /// Flips the active flag, saves, and returns the updated alarm so the
    /// caller can re-hand it to the OS scheduler.
    fun toggle(id: String): Alarm? =
        mutate(id) { it.copy(isActive = !it.isActive) }

    /// Postpones by [minutes] and re-activates, mirroring the Dart
    /// `snoozeAlarm`: same id and notification id, date moved to now.
    fun snooze(id: String, minutes: Int): Alarm? = mutate(id) {
        it.copy(
            date = System.currentTimeMillis() + minutes * 60_000L,
            isActive = true,
            snoozeMinutes = minutes,
        )
    }

    /// Replaces the alarm with the same id, keeping its stored ids, the way
    /// the Dart `changeAlarm` does.
    fun change(id: String, alarm: Alarm): Alarm? = mutate(id) { existing ->
        alarm.copy(id = existing.id, notificationId = existing.notificationId)
    }

    /// Removes the alarm with [id], mirroring the Dart `removeAlarm`.
    fun remove(id: String) {
        save(load().filterNot { it.id == id })
    }
    private fun mutate(id: String, transform: (Alarm) -> Alarm): Alarm? {
        val alarms = load()
        val existing = alarms.firstOrNull { it.id == id } ?: return null
        val updated = normalizeAlarms(listOf(transform(existing))).first()
        save(alarms.map { if (it.id == id) updated else it })
        return updated
    }
    companion object {
        fun defaultFile(): File = File(
            System.getProperty("java.io.tmpdir"),
            "flow-data" + File.separator + "alarms.json",
        )
    }
}

/// The Dart `isValidAlarmDate`: an active alarm must ring after now; an
/// inactive alarm may sit at any date.
fun isValidAlarmDate(date: Long, isActive: Boolean, now: Long): Boolean =
    !isActive || date > now

