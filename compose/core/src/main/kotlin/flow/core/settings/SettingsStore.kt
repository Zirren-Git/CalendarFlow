package flow.core.settings

import java.util.Properties

/// The appearance and general settings, ported from the Flutter `FlowSettings`.
///
/// Key names and defaults mirror the Dart storage one-for-one, so a settings
/// file written by either app reads the same. Only the appearance and general
/// fields are ported so far; the GTC, Skola24 and alarm fields follow with the
/// screens that need them (Phase 5).
data class FlowSettings(
    val locale: String = DEFAULT_LOCALE,
    val design: String = "",
    val customPrimary: String = DEFAULT_CUSTOM_PRIMARY,
    val customAccent: String = DEFAULT_CUSTOM_ACCENT,
    val customGradient: Boolean = false,
    val nativeTitleBar: Boolean = false,
    val syncMode: String = "noMobile",
    val startOfWeek: Int = 0,
    val density: String = "system",
    val highContrast: Boolean = false,
    val notificationsEnabled: Boolean = true,
    val calendarView: String = "list",
    val onboardingCompleted: Boolean = false,
    // The class picked in onboarding and Settings; the Dart keys are the
    // same strings, so a stored choice reads in both apps.
    val gtcClassCode: String = "",
    val skola24ClassCode: String = "",
) {
    companion object {
        const val DEFAULT_LOCALE = "sv"
        const val DEFAULT_CUSTOM_PRIMARY = "#35CDEF"
        const val DEFAULT_CUSTOM_ACCENT = "#35EF53"

        // The storage keys, identical to the Dart `FlowSettings` keys.
        const val KEY_LOCALE = "locale"
        const val KEY_DESIGN = "design"
        const val KEY_CUSTOM_PRIMARY = "customPrimary"
        const val KEY_CUSTOM_ACCENT = "customAccent"
        const val KEY_CUSTOM_GRADIENT = "customGradient"
        const val KEY_NATIVE_TITLE_BAR = "nativeTitleBar"
        const val KEY_SYNC_MODE = "syncMode"
        const val KEY_START_OF_WEEK = "startOfWeek"
        const val KEY_DENSITY = "density"
        const val KEY_HIGH_CONTRAST = "highContrast"
        const val KEY_NOTIFICATIONS = "notificationsEnabled"
        const val KEY_CALENDAR_VIEW = "calendarView"
        const val KEY_ONBOARDING_COMPLETED = "onboardingCompleted"
        const val KEY_GTC_CLASS_CODE = "gtcClassCode"
        const val KEY_SKOLA24_CLASS_CODE = "skola24ClassCode"

        private val HEX_COLOR = Regex("^#[0-9A-Fa-f]{6}$")

        /// Reads a stored colour as `#RRGGBB`, dropping anything malformed.
        /// Upper-cased so a typed colour and a report colour compare equal.
        fun normalizedColor(value: String?): String {
            val trimmed = value?.trim() ?: ""
            if (!HEX_COLOR.matches(trimmed)) return ""
            return "#" + trimmed.substring(1).uppercase()
        }

        /// Clamps a number of imported weeks to a sane range; used by later
        /// field groups, kept here so all normalisation lives in one place.
        fun normalizedStartOfWeek(value: Int?): Int =
            if (value == null || value < 0 || value > 6) 0 else value
    }
}

/// Reads and writes [FlowSettings] as a properties file, the desktop stand-in
/// for `SharedPreferences`. The file lives wherever the app decides its data
/// directory is; this class never picks a path by itself.
class SettingsStore(private val file: java.io.File) {

    fun load(): FlowSettings {
        val properties = Properties()
        if (file.exists()) {
            file.inputStream().use { properties.load(it) }
        }
        return FlowSettings(
            locale = properties.getProperty(FlowSettings.KEY_LOCALE) ?: FlowSettings.DEFAULT_LOCALE,
            design = properties.getProperty(FlowSettings.KEY_DESIGN) ?: "",
            customPrimary = FlowSettings.normalizedColor(
                properties.getProperty(FlowSettings.KEY_CUSTOM_PRIMARY),
            ).ifEmpty { FlowSettings.DEFAULT_CUSTOM_PRIMARY },
            customAccent = FlowSettings.normalizedColor(
                properties.getProperty(FlowSettings.KEY_CUSTOM_ACCENT),
            ).ifEmpty { FlowSettings.DEFAULT_CUSTOM_ACCENT },
            customGradient = properties.getProperty(FlowSettings.KEY_CUSTOM_GRADIENT).toBooleanSetting(),
            nativeTitleBar = properties.getProperty(FlowSettings.KEY_NATIVE_TITLE_BAR).toBooleanSetting(),
            syncMode = properties.getProperty(FlowSettings.KEY_SYNC_MODE) ?: "noMobile",
            startOfWeek = FlowSettings.normalizedStartOfWeek(
                properties.getProperty(FlowSettings.KEY_START_OF_WEEK)?.toIntOrNull(),
            ),
            density = properties.getProperty(FlowSettings.KEY_DENSITY) ?: "system",
            highContrast = properties.getProperty(FlowSettings.KEY_HIGH_CONTRAST).toBooleanSetting(),
            notificationsEnabled = properties.getProperty(FlowSettings.KEY_NOTIFICATIONS).toBooleanSetting(default = true),
            calendarView = properties.getProperty(FlowSettings.KEY_CALENDAR_VIEW) ?: "list",
            onboardingCompleted = properties.getProperty(FlowSettings.KEY_ONBOARDING_COMPLETED).toBooleanSetting(),
            gtcClassCode = properties.getProperty(FlowSettings.KEY_GTC_CLASS_CODE) ?: "",
            skola24ClassCode = properties.getProperty(FlowSettings.KEY_SKOLA24_CLASS_CODE) ?: "",
        )
    }

    fun save(settings: FlowSettings) {
        val properties = Properties()
        properties.setProperty(FlowSettings.KEY_LOCALE, settings.locale)
        properties.setProperty(FlowSettings.KEY_DESIGN, settings.design)
        properties.setProperty(FlowSettings.KEY_CUSTOM_PRIMARY, settings.customPrimary)
        properties.setProperty(FlowSettings.KEY_CUSTOM_ACCENT, settings.customAccent)
        properties.setProperty(FlowSettings.KEY_CUSTOM_GRADIENT, settings.customGradient.toString())
        properties.setProperty(FlowSettings.KEY_NATIVE_TITLE_BAR, settings.nativeTitleBar.toString())
        properties.setProperty(FlowSettings.KEY_SYNC_MODE, settings.syncMode)
        properties.setProperty(FlowSettings.KEY_START_OF_WEEK, settings.startOfWeek.toString())
        properties.setProperty(FlowSettings.KEY_DENSITY, settings.density)
        properties.setProperty(FlowSettings.KEY_HIGH_CONTRAST, settings.highContrast.toString())
        properties.setProperty(FlowSettings.KEY_NOTIFICATIONS, settings.notificationsEnabled.toString())
        properties.setProperty(FlowSettings.KEY_CALENDAR_VIEW, settings.calendarView)
        properties.setProperty(FlowSettings.KEY_ONBOARDING_COMPLETED, settings.onboardingCompleted.toString())
        properties.setProperty(FlowSettings.KEY_GTC_CLASS_CODE, settings.gtcClassCode)
        properties.setProperty(FlowSettings.KEY_SKOLA24_CLASS_CODE, settings.skola24ClassCode)
        file.parentFile?.mkdirs()
        file.outputStream().use { properties.store(it, "Flow settings") }
    }
}

/// A stored boolean, with the default the Dart side uses when the key is absent.
private fun String?.toBooleanSetting(default: Boolean = false): Boolean = this?.toBoolean() ?: default
