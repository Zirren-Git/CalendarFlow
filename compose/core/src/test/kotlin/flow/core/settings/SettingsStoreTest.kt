package flow.core.settings

import java.nio.file.Files
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class SettingsStoreTest {
    private fun tempFile() = Files.createTempDirectory("flow-settings").resolve("settings.properties").toFile()

    @Test
    fun missingFileYieldsTheDartDefaults() {
        val settings = SettingsStore(tempFile()).load()
        assertEquals("sv", settings.locale)
        assertEquals("", settings.design)
        assertEquals("#35CDEF", settings.customPrimary)
        assertEquals("#35EF53", settings.customAccent)
        assertTrue(settings.notificationsEnabled)
        assertFalse(settings.customGradient)
        assertEquals("list", settings.calendarView)
    }

    @Test
    fun settingsSurviveASaveLoadRoundTrip() {
        val file = tempFile()
        val store = SettingsStore(file)
        val settings = FlowSettings(
            locale = "en",
            design = "midnight",
            customPrimary = "#1A2B3C",
            customAccent = "#AABBCC",
            customGradient = true,
            calendarView = "month",
            onboardingCompleted = true,
        )
        store.save(settings)
        val restored = SettingsStore(file).load()
        assertEquals(settings, restored)
        // Normalisation keeps stored colours upper-case, like the Dart side.
        assertEquals("#1A2B3C", restored.customPrimary)
    }

    @Test
    fun malformedValuesFallBackToDefaults() {
        val file = tempFile()
        file.parentFile?.mkdirs()
        file.writeText(
            """
design=cool
customPrimary=not-a-colour
customAccent=#12
startOfWeek=99
notificationsEnabled=false
""".trimIndent(),
        )
        val settings = SettingsStore(file).load()
        assertEquals("cool", settings.design)
        assertEquals("#35CDEF", settings.customPrimary)
        assertEquals("#35EF53", settings.customAccent)
        assertEquals(0, settings.startOfWeek)
        assertFalse(settings.notificationsEnabled)
    }
}
