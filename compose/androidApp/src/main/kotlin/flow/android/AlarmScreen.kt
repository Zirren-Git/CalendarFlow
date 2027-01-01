package flow.android

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import flow.alarms.Alarm
import flow.alarms.AlarmStore
import flow.alarms.isValidAlarmDate
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter

/**
 * The Android alarm screen: the same list, switch, snooze and delete actions
 * as the desktop screen, plus the OS scheduling that makes an alarm ring with
 * the app closed.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AlarmScreen(store: AlarmStore) {
    val context = LocalContext.current
    var alarms by remember { mutableStateOf(store.load()) }
    var editing by remember { mutableStateOf<Alarm?>(null) }
    var showCreate by remember { mutableStateOf(false) }

    // Re-hand every stored alarm to the OS on startup, like the Dart cubit's
    // rescheduleAlarms.
    LaunchedEffect(Unit) {
        AndroidAlarmScheduling.rescheduleAll(context, store.load())
    }
    // Android 13+ asks for the notification permission at runtime; asking on
    // open is the same movement the Dart onboarding makes.
    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { }
    LaunchedEffect(Unit) {
        permissionLauncher.launch(android.Manifest.permission.POST_NOTIFICATIONS)
    }

    fun refresh() {
        alarms = store.load()
    }

    Scaffold(
        floatingActionButton = {
            FloatingActionButton(onClick = { showCreate = true }) {
                Text("Create")
            }
        },
    ) { padding ->
        Column(
            Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(16.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                "Alarms",
                style = MaterialTheme.typography.headlineMedium,
            )
            if (alarms.isEmpty()) {
                Text(
                    "There are no alarms to display.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            for (alarm in alarms.sortedBy { it.date }) {
                AlarmRow(
                    alarm = alarm,
                    onToggle = {
                        store.toggle(alarm.id)?.let { AndroidAlarmScheduling.schedule(context, it) }
                        refresh()
                    },
                    onSnooze = {
                        store.snooze(alarm.id, alarm.snoozeMinutes)
                            ?.let { AndroidAlarmScheduling.schedule(context, it) }
                        refresh()
                    },
                    onDelete = {
                        store.remove(alarm.id)
                        AndroidAlarmScheduling.cancel(context, alarm)
                        refresh()
                    },
                    onEdit = { editing = alarm },
                )
            }
        }
    }

    if (showCreate) {
        AlarmDialog(
            initial = null,
            onDismiss = { showCreate = false },
            onSave = { alarm ->
                val normalized = store.normalizeAlarms(listOf(alarm)).first()
                store.save(store.load() + normalized)
                AndroidAlarmScheduling.schedule(context, normalized)
                refresh()
                showCreate = false
            },
        )
    }
    editing?.let { alarm ->
        AlarmDialog(
            initial = alarm,
            onDismiss = { editing = null },
            onSave = { updated ->
                store.change(alarm.id, updated)
                    ?.let { AndroidAlarmScheduling.schedule(context, it) }
                refresh()
                editing = null
            },
        )
    }
}

/** One alarm row: switch, time, title and the snooze/delete actions. */
@Composable
private fun AlarmRow(
    alarm: Alarm,
    onToggle: () -> Unit,
    onSnooze: () -> Unit,
    onDelete: () -> Unit,
    onEdit: () -> Unit,
) {
    val dateTime = Instant.ofEpochMilli(alarm.date).atZone(ZoneId.systemDefault())
    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(18.dp),
        color = MaterialTheme.colorScheme.surfaceVariant,
    ) {
        Column(Modifier.padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Switch(checked = alarm.isActive, onCheckedChange = { onToggle() })
                Spacer(Modifier.width(8.dp))
                Text(
                    "Enabled",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.weight(1f),
                )
                TextButton(onClick = onSnooze) { Text("Snooze ${alarm.snoozeMinutes}m") }
                TextButton(onClick = onDelete) { Text("Delete") }
            }
            Text(
                dateTime.format(DateTimeFormatter.ofPattern("HH:mm")),
                style = MaterialTheme.typography.displaySmall,
            )
            Text(
                dateTime.format(DateTimeFormatter.ofPattern("EEEE d MMMM yyyy")),
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            if (alarm.title.isNotBlank()) {
                Text(alarm.title, style = MaterialTheme.typography.titleMedium)
            }
        }
    }
}

/** The create/edit dialog, the same shape as the desktop one. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AlarmDialog(
    initial: Alarm?,
    onDismiss: () -> Unit,
    onSave: (Alarm) -> Unit,
) {
    val zone = ZoneId.systemDefault()
    var date by remember {
        mutableStateOf(
            initial?.let { Instant.ofEpochMilli(it.date).atZone(zone).toLocalDate() }
                ?: LocalDate.now().plusDays(1),
        )
    }
    var time by remember {
        mutableStateOf(
            initial?.let { Instant.ofEpochMilli(it.date).atZone(zone).toLocalTime() }
                ?: LocalTime.of(8, 0),
        )
    }
    var title by remember { mutableStateOf(initial?.title ?: "") }
    var description by remember { mutableStateOf(initial?.description ?: "") }
    var isActive by remember { mutableStateOf(initial?.isActive ?: true) }
    var error by remember { mutableStateOf<String?>(null) }
    var showDatePicker by remember { mutableStateOf(false) }
    var showTimePicker by remember { mutableStateOf(false) }

    if (showDatePicker) {
        val dateState = rememberDatePickerState(
            initialSelectedDateMillis = date.atStartOfDay(ZoneOffset.UTC)
                .toInstant().toEpochMilli(),
        )
        DatePickerDialog(
            onDismissRequest = { showDatePicker = false },
            confirmButton = {
                TextButton(onClick = {
                    dateState.selectedDateMillis?.let {
                        date = Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()
                        error = null
                    }
                    showDatePicker = false
                }) { Text("OK") }
            },
        ) {
            DatePicker(state = dateState)
        }
    }
    if (showTimePicker) {
        val timeState = rememberTimePickerState(
            initialHour = time.hour,
            initialMinute = time.minute,
            is24Hour = true,
        )
        AlertDialog(
            onDismissRequest = { showTimePicker = false },
            confirmButton = {
                TextButton(onClick = {
                    time = LocalTime.of(timeState.hour, timeState.minute)
                    error = null
                    showTimePicker = false
                }) { Text("OK") }
            },
            text = { TimePicker(state = timeState) },
        )
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "Alarm" else "Edit alarm") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                if (error != null) {
                    Text(
                        error!!,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.error,
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    TextButton(onClick = { showDatePicker = true }) {
                        Text(date.format(DateTimeFormatter.ofPattern("yyyy-MM-dd")))
                    }
                    TextButton(onClick = { showTimePicker = true }) {
                        Text(time.format(DateTimeFormatter.ofPattern("HH:mm")))
                    }
                }
                OutlinedTextField(
                    value = title,
                    onValueChange = { title = it },
                    label = { Text("Name") },
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = description,
                    onValueChange = { description = it },
                    label = { Text("Description") },
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Switch(checked = isActive, onCheckedChange = { isActive = it; error = null })
                    Spacer(Modifier.width(8.dp))
                    Text("Enabled", style = MaterialTheme.typography.bodyMedium)
                }
            }
        },
        confirmButton = {
            TextButton(onClick = {
                val millis = date.atTime(time).atZone(zone).toInstant().toEpochMilli()
                if (!isValidAlarmDate(millis, isActive, System.currentTimeMillis())) {
                    error = "An active alarm must be scheduled in the future."
                    return@TextButton
                }
                onSave(
                    (initial ?: Alarm()).copy(
                        date = millis,
                        title = title,
                        description = description,
                        isActive = isActive,
                    ),
                )
            }) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}
