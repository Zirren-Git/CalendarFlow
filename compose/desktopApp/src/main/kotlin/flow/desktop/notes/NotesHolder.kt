package flow.desktop.notes

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import flow.data.FlowDatabase
import flow.data.NoteRecord
import flow.data.NoteRecordRepository
import java.io.File

/// Owns the one [NoteRecordRepository] the Notes screen reads through.
///
/// The screen is read-only for now: notes are edited through their
/// source services in the data flow. This wrapper keeps the snapshot
/// in sync with the database, matching the holder pattern used elsewhere.
class NotesHolder(path: String = defaultPath()) {
    private val db = FlowDatabase.open(path)
    private val repo = NoteRecordRepository(db)

    /// The notes the screen shows. Reading it inside composition subscribes to
    /// updates; [refresh] re-reads from the database.
    var notes by mutableStateOf(load())
        private set

    /// Reloads the snapshot from the database.
    fun refresh() {
        notes = load()
    }

    private fun load(): List<NoteRecord> = repo.all()

    companion object {
        fun defaultPath(): String = File(
            System.getProperty("java.io.tmpdir"),
            "flow-data" + File.separator + "notes.db",
        ).path
    }
}