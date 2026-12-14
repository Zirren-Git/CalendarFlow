package dev.flux.flow.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import dev.flux.flow.MainActivity
import dev.flux.flow.R
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Draws the home-screen widgets.
 *
 * One provider serves every widget the user places; the layout each instance
 * uses comes from the configuration activity, which stores the chosen kind as
 * the widget's own extra. That way a user can place several of them and each
 * shows what they asked for, without a new receiver per kind.
 *
 * The provider never talks to Flutter. It reads a snapshot the application
 * writes, so it works whether the app is running or not.
 */
class FlowWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val data = readSnapshot(context)
        for (appWidgetId in appWidgetIds) {
            val kind = WidgetPreferences.kindOf(context, appWidgetId)
            updateAppWidget(context, appWidgetManager, appWidgetId, kind, data)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) WidgetPreferences.remove(context, appWidgetId)
    }

    companion object {
        /** Reads the snapshot the Flutter application wrote. */
        fun readSnapshot(context: Context): WidgetData? {
            val file = File(context.filesDir, "widget_snapshot.json")
            if (!file.exists()) return null
            // Guarded because the application may be mid-write.
            return try {
                WidgetData.parse(file.readText())
            } catch (error: Exception) {
                null
            }
        }

        /** Asks every placed widget to redraw. */
        fun requestUpdate(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, FlowWidgetProvider::class.java)
            )
            if (ids.isEmpty()) return
            val intent = Intent(context, FlowWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            context.sendBroadcast(intent)
        }

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            kind: String,
            data: WidgetData?
        ) {
            val views = RemoteViews(context.packageName, layoutFor(kind))
            bind(context, views, kind, data, appWidgetId)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun layoutFor(kind: String): Int = when (kind) {
            WidgetPreferences.KIND_TODAY_EVENTS -> R.layout.widget_today_events
            WidgetPreferences.KIND_TODAY_LESSONS -> R.layout.widget_today_lessons
            WidgetPreferences.KIND_NEXT_TEST -> R.layout.widget_next
            WidgetPreferences.KIND_UPCOMING_TESTS -> R.layout.widget_upcoming_tests
            WidgetPreferences.KIND_NEXT_ALARM -> R.layout.widget_next
            WidgetPreferences.KIND_QUICK_ADD -> R.layout.widget_quick_add
            WidgetPreferences.KIND_SCHOOL_TODAY -> R.layout.widget_next
            WidgetPreferences.KIND_EXAM_COUNTDOWN -> R.layout.widget_next
            WidgetPreferences.KIND_FREE_PERIODS -> R.layout.widget_today_events
            else -> R.layout.widget_next
        }

        /** Fills one widget of [kind] with whatever [data] holds for it. */
        private fun bind(
            context: Context,
            views: RemoteViews,
            kind: String,
            data: WidgetData?,
            appWidgetId: Int
        ) {
            val timeFormat = SimpleDateFormat("HH:mm", Locale.getDefault())
            val dateFormat = SimpleDateFormat("d MMM", Locale.getDefault())

            when (kind) {
                WidgetPreferences.KIND_QUICK_ADD -> {
                    views.setOnClickPendingIntent(
                        R.id.widget_root,
                        openApp(context)
                    )
                    return
                }

                WidgetPreferences.KIND_NEXT_EVENT -> {
                    val entry = data?.nextEvent
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_next_event)
                    )
                    if (entry == null) bindEmpty(views, context) else {
                        views.setTextViewText(R.id.widget_title, entry.title)
                        views.setTextViewText(
                            R.id.widget_detail,
                            buildString {
                                append(timeFormat.format(Date(entry.start)))
                                if (entry.location.isNotEmpty()) {
                                    append(" · ")
                                    append(entry.location)
                                }
                            }
                        )
                    }
                }

                WidgetPreferences.KIND_NEXT_LESSON -> {
                    val entry = data?.nextLesson
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_next_lesson)
                    )
                    if (entry == null) bindEmpty(views, context) else {
                        views.setTextViewText(R.id.widget_title, entry.title)
                        views.setTextViewText(
                            R.id.widget_detail,
                            buildString {
                                append(timeFormat.format(Date(entry.start)))
                                if (entry.location.isNotEmpty()) {
                                    append(" · ")
                                    append(entry.location)
                                }
                            }
                        )
                    }
                }

                WidgetPreferences.KIND_NEXT_TEST -> {
                    val entry = data?.nextTest
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_next_test)
                    )
                    if (entry == null) bindEmpty(views, context) else {
                        views.setTextViewText(R.id.widget_title, entry.title)
                        views.setTextViewText(
                            R.id.widget_detail,
                            dateFormat.format(Date(entry.start))
                        )
                    }
                }

                WidgetPreferences.KIND_UPCOMING_TESTS -> {
                    val tests = data?.upcomingTests.orEmpty()
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_upcoming_tests)
                    )
                    if (tests.isEmpty()) {
                        bindEmpty(views, context)
                    } else {
                        views.setTextViewText(R.id.widget_title, tests.first().title)
                        views.setTextViewText(
                            R.id.widget_detail,
                            dateFormat.format(Date(tests.first().start))
                        )
                        val lines = tests.take(4).joinToString("\n") { entry ->
                            "${dateFormat.format(Date(entry.start))}  ${entry.title}"
                        }
                        views.setTextViewText(R.id.widget_list, lines)
                    }
                }

                WidgetPreferences.KIND_NEXT_ALARM -> {
                    val entry = data?.nextAlarm
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_next_alarm)
                    )
                    if (entry == null) bindEmpty(views, context) else {
                        views.setTextViewText(R.id.widget_title, entry.title)
                        views.setTextViewText(
                            R.id.widget_detail,
                            timeFormat.format(Date(entry.start))
                        )
                    }
                }

                WidgetPreferences.KIND_TODAY_EVENTS -> {
                    val events = data?.todayEvents.orEmpty()
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_today_events)
                    )
                    if (events.isEmpty()) {
                        bindEmpty(views, context)
                    } else {
                        views.setTextViewText(
                            R.id.widget_list,
                            events.take(6).joinToString("\n") { entry ->
                                "${timeFormat.format(Date(entry.start))}  ${entry.title}"
                            }
                        )
                    }
                }

                WidgetPreferences.KIND_TODAY_LESSONS -> {
                    val lessons = data?.todayLessons.orEmpty()
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_today_lessons)
                    )
                    if (lessons.isEmpty()) {
                        bindEmpty(views, context)
                    } else {
                        views.setTextViewText(
                            R.id.widget_list,
                            lessons.take(6).joinToString("\n") { entry ->
                                "${timeFormat.format(Date(entry.start))}  ${entry.title}"
                            }
                        )
                    }
                }

                WidgetPreferences.KIND_SCHOOL_TODAY -> {
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_school_today)
                    )
                    val entry = data?.nextEvent
                    val lines = mutableListOf<String>()
                    data?.nextLesson?.let { lesson ->
                        lines += "${context.getString(R.string.widget_next_lesson)} ${timeFormat.format(Date(lesson.start))} ${lesson.title}"
                    }
                    data?.nextTest?.let { test ->
                        lines += "${context.getString(R.string.widget_next_test)} ${dateFormat.format(Date(test.start))} ${test.title}"
                    }
                    data?.nextAlarm?.let { alarm ->
                        lines += "${context.getString(R.string.widget_next_alarm)} ${timeFormat.format(Date(alarm.start))} ${alarm.title}"
                    }
                    data?.upcomingTasks.orEmpty().take(3).forEach { task ->
                        lines += "${task.title} · ${task.subtitle}"
                    }
                    if (entry == null && lines.isEmpty()) {
                        bindEmpty(views, context)
                    } else {
                        views.setTextViewText(R.id.widget_title, entry?.title ?: context.getString(R.string.widget_today))
                        views.setTextViewText(
                            R.id.widget_detail,
                            entry?.let {
                                buildString {
                                    append(timeFormat.format(Date(entry.start)))
                                    if (entry.location.isNotEmpty()) {
                                        append(" · ")
                                        append(entry.location)
                                    }
                                }
                            } ?: ""
                        )
                        views.setTextViewText(R.id.widget_list, lines.joinToString("\n"))
                    }
                }

                WidgetPreferences.KIND_EXAM_COUNTDOWN -> {
                    val test = data?.nextTest
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_exam_countdown)
                    )
                    if (test == null) {
                        bindEmpty(views, context)
                    } else {
                        val now = System.currentTimeMillis()
                        val midnight = test.start - (test.start % 86400000L)
                        val days = ((midnight - now) / 86400000L).toInt() + 1
                        views.setTextViewText(R.id.widget_title, test.title)
                        views.setTextViewText(
                            R.id.widget_detail,
                            if (days <= 0) dateFormat.format(Date(test.start)) else "$days d"
                        )
                        views.setTextViewText(
                            R.id.widget_list,
                            data.upcomingTests.take(4).joinToString("\n") { entry ->
                                "${dateFormat.format(Date(entry.start))}  ${entry.title}"
                            }
                        )
                    }
                }

                WidgetPreferences.KIND_FREE_PERIODS -> {
                    val periods = data?.freePeriods.orEmpty()
                    views.setTextViewText(
                        R.id.widget_caption,
                        context.getString(R.string.widget_free_periods)
                    )
                    if (periods.isEmpty()) {
                        bindEmpty(views, context)
                    } else {
                        views.setTextViewText(R.id.widget_title, context.getString(R.string.widget_today))
                        views.setTextViewText(R.id.widget_detail, "")
                        views.setTextViewText(
                            R.id.widget_list,
                            periods.take(6).joinToString("\n") { entry ->
                                buildString {
                                    append(timeFormat.format(Date(entry.start)))
                                    append(" – ")
                                    append(timeFormat.format(Date(entry.effectiveEnd)))
                                }
                            }
                        )
                    }
                }
            }

            views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
        }

        /** Shows the empty state and hides the fields that would be stale. */
        private fun bindEmpty(views: RemoteViews, context: Context) {
            views.setTextViewText(R.id.widget_title, "")
            views.setTextViewText(R.id.widget_detail, "")
            views.setTextViewText(
                R.id.widget_list,
                context.getString(R.string.widget_nothing_scheduled)
            )
        }

        private fun openApp(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
            return PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}