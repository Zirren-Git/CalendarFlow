package flow.desktop

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.VerticalDivider
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.application
import flow.bridge.RustLibrary
import flow.desktop.alarms.AlarmsHolder
import flow.desktop.alarms.AlarmScheduler
import flow.desktop.alarms.AlarmsScreen
import flow.desktop.calendar.CalendarScreen
import flow.desktop.food.FoodScreen
import flow.desktop.notes.NotesHolder
import flow.desktop.notes.NotesScreen
import flow.desktop.onboarding.OnboardingScreen
import flow.desktop.settings.SettingsScreen
import flow.desktop.dashboard.AppDataHolder
import flow.desktop.dashboard.DashboardScreen
import flow.desktop.settings.SettingsStoreHolder
import flow.desktop.tasks.TasksHolder
import flow.desktop.tasks.TasksScreen
import flow.desktop.theme.PlannerSpacing
import flow.desktop.theme.designToMaterial
import flow.desktop.theme.hairlineOn
import flow.desktop.theme.resolveDesign

/// Phase 4: the window shell. The design picked in Settings drives the whole
/// window live, because the settings state is read inside composition here.
fun main() = application {
    // Resolve the Rust core's native library before any bridge call.
    RustLibrary.install()
    Window(onCloseRequest = ::exitApplication, title = "Flow") {
        // One store for the whole app; the default file lives under the temp
        // dir until the app shell phase gives us a real data directory.
        val holder = remember { SettingsStoreHolder() }
        val dataHolder = remember { AppDataHolder() }
        // One tasks store for the whole app; default file under the temp
        // dir until the app shell phase provides a real data directory.
        val tasksHolder = remember { TasksHolder() }
        // One notes store for the whole app; default file under the temp
        // dir until the app shell phase provides a real data directory.
        val notesHolder = remember { NotesHolder() }
        // One alarms store for the whole app; default file under the temp
        // dir until the app shell phase provides a real data directory.
        val alarmsHolder = remember { AlarmsHolder() }
        FlowApp(holder, dataHolder, tasksHolder, notesHolder, alarmsHolder)
    }
}

private enum class Destination(val label: String) {
    Settings("Settings"),
    Dashboard("Dashboard"),
    Calendar("Calendar"),
    Food("Food"),
    Alarms("Alarms"),
    Notes("Notes"),
    Tasks("Tasks"),
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun FlowApp(
    holder: SettingsStoreHolder,
    dataHolder: AppDataHolder,
    tasksHolder: TasksHolder,
    notesHolder: NotesHolder,
    alarmsHolder: AlarmsHolder,
) {
    val settings = holder.settings
    // Recomputed whenever the stored settings change, so tapping a design
    // preview card re-themes the window without a restart.
    val design = resolveDesign(settings)
    val scheme = designToMaterial(design)
    // The alarm scheduler runs for the lifetime of the window, not just while
    // the Alarms screen is open: an alarm must ring on another tab too.
    val alarmScheduler = remember {
        AlarmScheduler(
            alarms = { alarmsHolder.alarms },
            notificationsEnabled = { holder.settings.notificationsEnabled },
        )
    }
    DisposableEffect(alarmScheduler) {
        alarmScheduler.start()
        onDispose { alarmScheduler.stop() }
    }
    var destination by remember { mutableStateOf(Destination.Settings) }

    MaterialTheme(colorScheme = scheme) {
        Surface(modifier = Modifier.fillMaxSize(), color = scheme.background) {
            // First run: the onboarding wizard stands in for the whole
            // window until onboarding is completed or skipped.
            if (!settings.onboardingCompleted) {
                OnboardingScreen(holder)
                return@Surface
            }
            Row(Modifier.fillMaxSize()) {
                NavigationRail(
                    containerColor = scheme.surface,
                    contentColor = scheme.onSurface,
                ) {
                    NavigationRailItem(
                        selected = destination == Destination.Settings,
                        onClick = { destination = Destination.Settings },
                        icon = { Icon(Icons.Default.Settings, contentDescription = null) },
                        label = { Text(Destination.Settings.label) },
                    )
                    NavigationRailItem(
                        selected = destination == Destination.Dashboard,
                        onClick = { destination = Destination.Dashboard },
                        icon = { Icon(Icons.Default.DateRange, contentDescription = null) },
                        label = { Text(Destination.Dashboard.label) },
                    )
                    NavigationRailItem(
                        selected = destination == Destination.Calendar,
                        onClick = { destination = Destination.Calendar },
                        icon = { Icon(Icons.Default.DateRange, contentDescription = null) },
                        label = { Text(Destination.Calendar.label) },
                    )
                    // Favorite stands in for the canteen bowl icon: the app
                    // does not depend on material-icons-extended, where the
                    // bowl icon would live.
                    NavigationRailItem(
                        selected = destination == Destination.Food,
                        onClick = { destination = Destination.Food },
                        icon = { Icon(Icons.Default.Favorite, contentDescription = null) },
                        label = { Text(Destination.Food.label) },
                    )
                    NavigationRailItem(
                        selected = destination == Destination.Alarms,
                        onClick = { destination = Destination.Alarms },
                        icon = { Icon(Icons.Default.Notifications, contentDescription = null) },
                        label = { Text(Destination.Alarms.label) },
                    )
                    NavigationRailItem(
                        selected = destination == Destination.Notes,
                        onClick = { destination = Destination.Notes },
                        icon = { Icon(Icons.Default.DateRange, contentDescription = null) },
                        label = { Text(Destination.Notes.label) },
                    )
                    // Icons.Default.List lives in material-icons-extended,
                    // which the app does not depend on; DateRange stands in
                    // (same fallback the Dashboard entry uses).
                    NavigationRailItem(
                        selected = destination == Destination.Tasks,
                        onClick = { destination = Destination.Tasks },
                        icon = { Icon(Icons.Default.DateRange, contentDescription = null) },
                        label = { Text(Destination.Tasks.label) },
                    )
                }
                // Hairline between rail and content, per the design system.
                VerticalDivider(color = hairlineOn(scheme.background))
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxSize(),
                ) {
                    when (destination) {
                        Destination.Settings -> SettingsScreen(holder)
                        Destination.Dashboard -> DashboardScreen(dataHolder, design)
                        Destination.Calendar -> CalendarScreen(dataHolder, design, settings.startOfWeek)
                        // The food screen reads the cached files itself and
                        // needs no holder; there is no fetching on purpose.
                        Destination.Food -> FoodScreen(design)
                        Destination.Alarms -> AlarmsScreen(alarmsHolder, design)
                        Destination.Notes -> NotesScreen(notesHolder, design)
                        // The screen reads holder.tasks and the design
                        // palette in composition, so state and design
                        // changes re-render it automatically.
                        Destination.Tasks -> TasksScreen(tasksHolder, design)
                    }
                }
            }
        }
    }
}