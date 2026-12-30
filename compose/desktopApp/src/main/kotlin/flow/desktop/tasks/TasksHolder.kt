package flow.desktop.tasks

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import flow.data.SchoolLinkKind
import flow.data.SchoolTask
import flow.data.TaskStore
import java.io.File

/// Owns the one [TaskStore] the Tasks screen reads through, wrapped in Compose
/// state so every mutation re-composes the screen (same holder pattern as
/// [flow.desktop.dashboard.AppDataHolder]).
///
/// All list semantics (trimming, sorting, id generation, saving) live in
/// [TaskStore]; this class only keeps the Compose-visible snapshot in sync
/// with the store, mirroring the Dart `TaskCubit`, which likewise just wraps
/// the persistence and notifies listeners.
///
/// The file path is a constructor parameter so tests can point it at a temp
/// file; the default sits under the system temp dir until the app shell phase
/// provides a real per-user data directory (same convention as
/// `AppDataHolder.defaultPath`).
class TasksHolder(path: String = defaultPath()) {
    private val store = TaskStore(File(path))

    /// What the screen shows. Reading it inside composition subscribes to
    /// updates; every mutator below re-reads from the store afterwards so the
    /// snapshot always reflects the stored (trimmed, sorted) list.
    var tasks by mutableStateOf(load())
        private set

    /// Adds [task], mirroring the Dart cubit `addTask`. The store trims the
    /// title/notes/linkId and generates the id; the screen passes them raw.
    fun add(title: String, notes: String = "") {
        store.addTask(
            SchoolTask(
                id = "",
                title = title,
                notes = notes,
            ),
        )
        refresh()
    }

    /// Replaces the task with the same id, mirroring the Dart `updateTask`.
    fun update(task: SchoolTask) {
        store.updateTask(task)
        refresh()
    }

    /// Flips the done flag, mirroring the Dart `toggleTask`.
    fun toggle(id: String) {
        store.toggleTask(id)
        refresh()
    }

    /// Removes the task with [id], mirroring the Dart `removeTask`.
    fun remove(id: String) {
        store.removeTask(id)
        refresh()
    }

    /// Drops every done task, mirroring the Dart `clearCompleted`.
    fun clearCompleted() {
        store.clearCompleted()
        refresh()
    }

    /// Tasks attached to [kind] and [linkId], mirroring the Dart `tasksFor`.
    fun tasksFor(kind: SchoolLinkKind, linkId: String): List<SchoolTask> =
        store.tasksFor(kind, linkId)

    /// Reloads the snapshot from the store. Synchronous on purpose, like
    /// [flow.desktop.dashboard.AppDataHolder.refresh]: the file is small and
    /// threading it would only add bugs at this data volume.
    fun refresh() {
        tasks = store.load()
    }

    private fun load(): List<SchoolTask> = store.load()

    companion object {
        fun defaultPath(): String = File(
            System.getProperty("java.io.tmpdir"),
            "flow-data" + File.separator + "tasks.json",
        ).path
    }
}