package dev.flux.flow.widgets

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.Spinner
import dev.flux.flow.R

/** Where each widget is configured. */
object WidgetPreferences {
    private const val PREFS_NAME = "flow_widgets"
    private const val KEY_KIND = "kind"

    const val KIND_NEXT_EVENT = "next_event"
    const val KIND_NEXT_LESSON = "next_lesson"
    const val KIND_TODAY_EVENTS = "today_events"
    const val KIND_TODAY_LESSONS = "today_lessons"
    const val KIND_NEXT_TEST = "next_test"
    const val KIND_UPCOMING_TESTS = "upcoming_tests"
    const val KIND_NEXT_ALARM = "next_alarm"
    const val KIND_QUICK_ADD = "quick_add"
    const val KIND_SCHOOL_TODAY = "school_today"
    const val KIND_EXAM_COUNTDOWN = "exam_countdown"
    const val KIND_FREE_PERIODS = "free_periods"

    fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun kindOf(context: Context, appWidgetId: Int): String =
        prefs(context).getString(key(appWidgetId), KIND_NEXT_EVENT)
            ?: KIND_NEXT_EVENT

    fun save(context: Context, appWidgetId: Int, kind: String) {
        prefs(context).edit().putString(key(appWidgetId), kind).apply()
    }

    fun remove(context: Context, appWidgetId: Int) {
        prefs(context).edit().remove(key(appWidgetId)).apply()
    }

    private fun key(appWidgetId: Int) = "widget_$appWidgetId${KEY_KIND}"
}

/**
 * The builder: what the user picks when they place a widget.
 *
 * Android shows this when a widget is added, which is the moment the user can
 * say what they want to see. Everything chosen here is remembered against the
 * widget's id, so a user can place several and each shows what they asked for.
 */
class WidgetConfigActivity : Activity() {

    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.widget_config)

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        // Cancelling gives the widget back to the system, which is the
        // documented way to decline adding one.
        setResult(RESULT_CANCELED, resultIntent())

        val spinner = findViewById<Spinner>(R.id.widget_kind)
        val labels = resources.getStringArray(R.array.widget_kind_labels)
        spinner.adapter = ArrayAdapter(this, android.R.layout.simple_list_item_1, labels)

        findViewById<Button>(R.id.widget_save).setOnClickListener {
            val kind = kindAt(spinner.selectedItemPosition)
            WidgetPreferences.save(this, appWidgetId, kind)
            // Redraw straight away rather than waiting for the next refresh.
            FlowWidgetProvider.requestUpdate(this)
            setResult(RESULT_OK, resultIntent())
            finish()
        }
    }

    private fun resultIntent(): Intent = Intent().apply {
        putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
    }

    private fun kindAt(position: Int): String = when (position) {
        1 -> WidgetPreferences.KIND_NEXT_LESSON
        2 -> WidgetPreferences.KIND_TODAY_EVENTS
        3 -> WidgetPreferences.KIND_TODAY_LESSONS
        4 -> WidgetPreferences.KIND_NEXT_TEST
        5 -> WidgetPreferences.KIND_UPCOMING_TESTS
        6 -> WidgetPreferences.KIND_NEXT_ALARM
        7 -> WidgetPreferences.KIND_QUICK_ADD
        8 -> WidgetPreferences.KIND_SCHOOL_TODAY
        9 -> WidgetPreferences.KIND_EXAM_COUNTDOWN
        10 -> WidgetPreferences.KIND_FREE_PERIODS
        else -> WidgetPreferences.KIND_NEXT_EVENT
    }
}