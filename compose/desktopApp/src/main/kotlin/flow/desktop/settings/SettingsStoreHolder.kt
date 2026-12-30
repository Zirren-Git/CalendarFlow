package flow.desktop.settings

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import flow.core.settings.FlowSettings
import flow.core.settings.SettingsStore
import java.io.File

/// Owns the one [SettingsStore] the UI writes through, wrapped in Compose
/// state so any change re-composes the screens (and, in Main, re-themes the
/// window live).
///
/// The file path is a constructor parameter so tests can point it at a
/// temp file; the default sits under the system temp dir because the real
/// per-user data directory arrives with the app shell phase.
class SettingsStoreHolder(
    file: File = defaultFile(),
) {
    private val store = SettingsStore(file)

    /// The current settings. Reads inside composition subscribe to updates.
    var settings by mutableStateOf(store.load())
        private set

    /// Applies one change, updates state and persists in the same step, so
    /// the UI never shows a value that is not on disk.
    fun update(transform: (FlowSettings) -> FlowSettings) {
        val next = transform(settings)
        settings = next
        store.save(next)
    }

    companion object {
        fun defaultFile(): File = File(
            System.getProperty("java.io.tmpdir"),
            "flow-settings" + File.separator + "settings.properties",
        )
    }
}