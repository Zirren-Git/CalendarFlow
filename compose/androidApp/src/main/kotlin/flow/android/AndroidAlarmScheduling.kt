package flow.android

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import flow.alarms.Alarm

/**
 * Hands alarms to the Android operating system so they ring even when the
 * app is closed, the behaviour the Dart app gets from
 * `flutter_local_notifications.zonedSchedule`.
 *
 * Inactive alarms and alarms in the past are cancelled instead, mirroring the
 * Dart `_scheduleAlarm`. A device that refuses exact alarms (permission not
 * granted on Android 12+) falls back to an inexact alarm rather than losing
 * the reminder entirely.
 */
object AndroidAlarmScheduling {
    fun schedule(context: Context, alarm: Alarm) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pendingIntent(context, alarm)
        if (!alarm.isActive || alarm.date <= System.currentTimeMillis()) {
            manager.cancel(pending)
            return
        }
        try {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, alarm.date, pending)
        } catch (_: SecurityException) {
            manager.set(AlarmManager.RTC_WAKEUP, alarm.date, pending)
        }
    }

    fun cancel(context: Context, alarm: Alarm) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        manager.cancel(pendingIntent(context, alarm))
    }

    /**
     * Re-hands every stored alarm to the OS, mirroring the Dart
     * `rescheduleAlarms` on startup: the OS keeps alarms across reboots only
     * while the app holds them, so a fresh schedule is cheap insurance.
     */
    fun rescheduleAll(context: Context, alarms: List<Alarm>) {
        for (alarm in alarms) schedule(context, alarm)
    }

    private fun pendingIntent(context: Context, alarm: Alarm): PendingIntent {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            putExtra(AlarmReceiver.EXTRA_TITLE, alarm.title)
            putExtra(AlarmReceiver.EXTRA_DESCRIPTION, alarm.description)
            putExtra(AlarmReceiver.EXTRA_ID, alarm.notificationId)
        }
        return PendingIntent.getBroadcast(
            context,
            alarm.notificationId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
