package flow.desktop.alarms

import flow.alarms.Alarm

import java.awt.Color
import java.awt.Font
import java.awt.SystemTray
import java.awt.TrayIcon
import java.awt.image.BufferedImage
import kotlin.concurrent.thread

/// Fires due alarms while the app runs and shows them as system tray
/// notifications.
///
/// The Dart app schedules through `flutter_local_notifications`, which is
/// Android-only, so the desktop app cannot hand alarms to the operating
/// system the same way. This scheduler watches the alarm list on a timer and
/// raises a tray balloon when an alarm falls due, which is the closest
/// desktop equivalent available without a background service.
///
/// Limits, noted for the report: alarms only ring while Flow is open, and a
/// machine with no system tray gets nothing. True OS-level scheduling (for
/// example Windows Task Scheduler entries) would need per-alarm task
/// creation and deletion on the user's machine, which is a separate
/// decision.
class AlarmScheduler(
    private val alarms: () -> List<Alarm>,
    private val notificationsEnabled: () -> Boolean,
) {
    private val firedIds = mutableSetOf<String>()

    @Volatile
    private var running = false

    private var worker: Thread? = null

    fun start() {
        if (running) return
        running = true
        worker = thread(isDaemon = true, name = "flow-alarm-scheduler") {
            while (running) {
                tick()
                try {
                    Thread.sleep(TICK_MS)
                } catch (_: InterruptedException) {
                    return@thread
                }
            }
        }
    }

    fun stop() {
        running = false
        worker?.interrupt()
        worker = null
    }

    /// Checks the alarm list once. An alarm fires when it is active, not
    /// fired before, and its time is now or within the last grace window:
    /// the Dart side never schedules a past alarm, so a past date outside
    /// the window is treated as already elapsed and stays silent.
    private fun tick() {
        if (!notificationsEnabled()) return
        val now = System.currentTimeMillis()
        for (alarm in alarms()) {
            if (!alarm.isActive) continue
            if (firedIds.contains(alarm.id)) continue
            if (alarm.date <= now && alarm.date > now - GRACE_MS) {
                firedIds.add(alarm.id)
                raise(alarm)
            }
        }
    }

    /// Shows one tray balloon. A machine without a tray, or a failed raise,
    /// is swallowed: the alarm list still shows the alarm either way.
    private fun raise(alarm: Alarm) {
        try {
            if (!SystemTray.isSupported()) return
            val tray = SystemTray.getSystemTray()
            val item = TrayIcon(makeIcon(), "Flow", null)
            tray.add(item)
            item.displayMessage(
                alarm.title.ifBlank { "Alarm" },
                alarm.description,
                TrayIcon.MessageType.INFO,
            )
            // Keep the tray icon only while the balloon is up.
            thread(isDaemon = true) {
                try {
                    Thread.sleep(ICON_LIFETIME_MS)
                    tray.remove(item)
                } catch (_: Exception) {
                }
            }
        } catch (_: Exception) {
        }
    }

    /// A small generated icon: a filled disc with an exclamation mark, so
    /// the tray needs no bundled image asset.
    private fun makeIcon(): BufferedImage {
        val size = 32
        val image = BufferedImage(size, size, BufferedImage.TYPE_INT_ARGB)
        val graphics = image.createGraphics()
        try {
            graphics.color = Color(245, 158, 11)
            graphics.fillOval(0, 0, size, size)
            graphics.color = Color.WHITE
            graphics.font = Font(Font.SANS_SERIF, Font.BOLD, 22)
            val metrics = graphics.fontMetrics
            val text = "!"
            graphics.drawString(
                text,
                (size - metrics.stringWidth(text)) / 2,
                (size - metrics.height) / 2 + metrics.ascent,
            )
        } finally {
            graphics.dispose()
        }
        return image
    }

    companion object {
        /// How often the alarm list is checked.
        const val TICK_MS = 30_000L

        /// How long past its time an alarm may still ring. The Dart side
        /// cancels alarms that fall in the past before they ring; the grace
        /// window covers the tick interval so a due alarm is not missed
        /// between two ticks.
        const val GRACE_MS = 5 * 60_000L

        /// How long a tray icon stays visible after a balloon.
        const val ICON_LIFETIME_MS = 10_000L
    }
}
