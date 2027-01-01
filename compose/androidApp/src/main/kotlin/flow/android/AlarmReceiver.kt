package flow.android

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import flow.alarms.Alarm

/**
 * Woken by the AlarmManager when an alarm falls due, which is what makes the
 * alarm ring with the app closed. Mirrors the Dart app's notification: a
 * high-importance channel, an auto-cancel notification with the alarm's title
 * and description.
 */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra(EXTRA_TITLE).orEmpty().ifBlank { "Alarm" }
        val description = intent.getStringExtra(EXTRA_DESCRIPTION).orEmpty()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Alarm", NotificationManager.IMPORTANCE_HIGH),
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(description)
            .setAutoCancel(true)
            .build()
        manager.notify(intent.getIntExtra(EXTRA_ID, 0), notification)
    }

    companion object {
        const val CHANNEL_ID = "flow_alarm"
        const val EXTRA_TITLE = "flow.alarm.title"
        const val EXTRA_DESCRIPTION = "flow.alarm.description"
        const val EXTRA_ID = "flow.alarm.id"
    }
}
