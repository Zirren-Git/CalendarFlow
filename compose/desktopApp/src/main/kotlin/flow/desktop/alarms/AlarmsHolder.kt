package flow.desktop.alarms

import flow.alarms.Alarm
import flow.alarms.AlarmStore

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.io.File

/// Owns the one [AlarmStore] the Alarms screen reads through, wrapped in
/// Compose state so every mutation re-composes the screen (same holder
/// pattern as [flow.desktop.tasks.TasksHolder]).
///
/// All list semantics (normalization, id generation, saving) live in
/// [AlarmStore]; this class only keeps the Compose-visible snapshot in sync
/// with the store, mirroring the Dart `AlarmCubit`, which likewise wraps the
/// persistence and notifies listeners.
class AlarmsHolder(path: String = defaultPath()) {
    private val store = AlarmStore(File(path))

    /// What the screen shows. Reading it inside composition subscribes to
    /// updates; every mutator below re-reads from the store afterwards so the
    /// snapshot always reflects the stored (normalized) list.
    var alarms by mutableStateOf(load())
        private set

    /// Adds [alarm], mirroring the Dart `addAlarm`. The store generates the
    /// id and the notification id when they are missing.
    fun add(alarm: Alarm) {
        val normalized = store.normalizeAlarms(listOf(alarm)).first()
        store.save(alarms + normalized)
        refresh()
    }

    /// Replaces the alarm with the same id, mirroring the Dart `changeAlarm`.
    /// The stored id and notification id win, like the Dart cubit does.
    fun change(id: String, alarm: Alarm) {
        val existing = alarms.firstOrNull { it.id == id } ?: return
        val replacement = alarm.copy(id = existing.id, notificationId = existing.notificationId)
        val normalized = store.normalizeAlarms(listOf(replacement)).first()
        store.save(alarms.map { if (it.id == id) normalized else it })
        refresh()
    }

    /// Flips the active flag, mirroring the Dart toggle path on the page.
    fun toggle(id: String) {
        val existing = alarms.firstOrNull { it.id == id } ?: return
        change(id, existing.copy(isActive = !existing.isActive))
    }

    /// Removes the alarm with [id], mirroring the Dart `removeAlarm`.
    fun remove(id: String) {
        store.save(alarms.filterNot { it.id == id })
        refresh()
    }

    /// Postpones [id] by [minutes], mirroring the Dart `snoozeAlarm`: the
    /// same alarm keeps its id and notification id, the date moves to now
    /// plus the snooze, and it is active again.
    fun snooze(id: String, minutes: Int) {
        val existing = alarms.firstOrNull { it.id == id } ?: return
        change(
            id,
            existing.copy(
                date = System.currentTimeMillis() + minutes * 60_000L,
                isActive = true,
                snoozeMinutes = minutes,
            ),
        )
    }

    /// Reloads the snapshot from the store. Synchronous on purpose, like
    /// [flow.desktop.tasks.TasksHolder.refresh].
    fun refresh() {
        alarms = store.load()
    }

    private fun load(): List<Alarm> = store.load()

    companion object {
        fun defaultPath(): String = File(
            System.getProperty("java.io.tmpdir"),
            "flow-data" + File.separator + "alarms.json",
        ).path
    }
}
