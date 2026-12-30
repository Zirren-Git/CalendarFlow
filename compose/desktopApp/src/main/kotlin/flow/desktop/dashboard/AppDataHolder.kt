package flow.desktop.dashboard

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import flow.data.CalendarItemRecordRepository
import flow.data.CalendarItemRecord
import flow.data.EventRecordRepository
import flow.data.FlowDatabase
import flow.data.NoteRecord
import flow.data.NoteRecordRepository
import java.io.File
import java.time.LocalDate
import java.time.ZoneId

/// One dashboard read, split the way the screen shows it. Records keep their
/// epoch-millis timestamps; the split into day buckets happens here so the
/// screen stays presentation-only, as the design system requires.
data class DashboardSnapshot(
    val today: List<CalendarItemRecord> = emptyList(),
    val upcoming: List<CalendarItemRecord> = emptyList(),
    val notes: List<NoteRecord> = emptyList(),
)

/// Owns the one [FlowDatabase] the dashboard reads through, wrapped in
/// Compose state so [refresh] re-composes the screen (same holder pattern as
/// [flow.desktop.settings.SettingsStoreHolder]).
///
/// The database file path is a constructor parameter so tests can point it at
/// a temp file; the default sits under the system temp dir because the real
/// per-user data directory arrives with the app shell phase.
class AppDataHolder(path: String = defaultPath()) {
    private val db = FlowDatabase.open(path)

    /// The repositories, exposed so later screens can reuse this one database.
    val events = EventRecordRepository(db)
    val calendarItems = CalendarItemRecordRepository(db)
    val notes = NoteRecordRepository(db)

    /// What the dashboard shows. Reads inside composition subscribe to updates.
    var snapshot by mutableStateOf(load())
        private set

    /// Reloads everything from the database. Synchronous on purpose: the
    /// tables behind the dashboard are small, and moving this to a background
    /// dispatcher before there is real data volume would only add threading
    /// bugs. Revisit when the row counts grow.
    fun refresh() {
        snapshot = load()
    }

    /// Reads the three tables the dashboard shows and splits the timed
    /// calendar items into Today (start falls on the current local day) and
    /// Upcoming (start is tomorrow or later). The repository already orders
    /// by start, so the split keeps that order. Items without a start stay
    /// out of both sections; the dashboard has no time line to place them on.
    private fun load(): DashboardSnapshot {
        val zone = ZoneId.systemDefault()
        val today = LocalDate.now()
        val dayStart = today.atStartOfDay(zone).toInstant().toEpochMilli()
        val nextDayStart = today.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
        val timed = calendarItems.all()
        return DashboardSnapshot(
            today = timed.filter { item ->
                val start = item.start ?: return@filter false
                start >= dayStart && start < nextDayStart
            },
            upcoming = timed.filter { item ->
                val start = item.start ?: return@filter false
                start >= nextDayStart
            },
            notes = notes.all(),
        )
    }

    companion object {
        fun defaultPath(): String = File(
            System.getProperty("java.io.tmpdir"),
            "flow-dashboard" + File.separator + "dashboard.db",
        ).path
    }
}