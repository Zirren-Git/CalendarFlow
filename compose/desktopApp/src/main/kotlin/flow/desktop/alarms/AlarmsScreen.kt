package flow.desktop.alarms

import flow.alarms.Alarm
import flow.alarms.isValidAlarmDate

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.DatePicker
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import flow.core.DesignPalette
import flow.desktop.theme.PlannerSpacing
import flow.desktop.theme.hairlineOn
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter

// The screen is presentation only: it reads holder.alarms and keeps every
// bit of state (which dialog is open) in composition, so screens never own
// data or storage logic, matching the Tasks and Calendar screens.

/// The alarms screen: one card per alarm, soonest first, like the Flutter
/// page's grid.
@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun AlarmsScreen(holder: AlarmsHolder, design: DesignPalette) {
    val scheme = MaterialTheme.colorScheme
    val accent = Color(design.primary.toLong())
    val alarms = holder.alarms.sortedBy { it.date }

    // null = the dialog is closed; a value opens it for create (handled
    // separately) or edit.
    var editing by remember { mutableStateOf<Alarm?>(null) }
    var showCreate by remember { mutableStateOf(false) }
    var pendingDelete by remember { mutableStateOf<Alarm?>(null) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(PlannerSpacing.XL),
        verticalArrangement = Arrangement.spacedBy(PlannerSpacing.L),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                "Alarms",
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold,
                    letterSpacing = (-0.6).sp,
                ),
            )
            Button(onClick = { showCreate = true }) {
                Icon(Icons.Default.Add, contentDescription = null)
                Spacer(Modifier.width(PlannerSpacing.S))
                Text("Create")
            }
        }

        if (alarms.isEmpty()) {
            Box(
                Modifier
                    .fillMaxWidth()
                    .padding(PlannerSpacing.XXL),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    "There are no alarms to display.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = scheme.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                )
            }
        } else {
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
                verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
            ) {
                for (alarm in alarms) {
                    AlarmCard(
                        alarm = alarm,
                        accent = accent,
                        onToggle = { holder.toggle(alarm.id) },
                        onSnooze = { holder.snooze(alarm.id, alarm.snoozeMinutes) },
                        onDelete = { pendingDelete = alarm },
                        onEdit = { editing = alarm },
                    )
                }
            }
        }
    }

    if (showCreate) {
        AlarmDialog(
            initial = null,
            onDismiss = { showCreate = false },
            onSave = { alarm ->
                holder.add(alarm)
                showCreate = false
            },
        )
    }
    editing?.let { alarm ->
        AlarmDialog(
            initial = alarm,
            onDismiss = { editing = null },
            onSave = { updated ->
                holder.change(alarm.id, updated)
                editing = null
            },
        )
    }
    pendingDelete?.let { alarm ->
        val name = alarm.title.ifBlank { "Alarm" }
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            title = { Text("Delete alarm $name") },
            text = { Text("Are you sure you want to delete the alarm $name?") },
            confirmButton = {
                TextButton(onClick = {
                    holder.remove(alarm.id)
                    pendingDelete = null
                }) { Text("Delete") }
            },
            dismissButton = {
                TextButton(onClick = { pendingDelete = null }) { Text("Cancel") }
            },
        )
    }
}

/// One alarm card: the enable switch and actions on top, the big time in the
/// middle and the title below, mirroring the Flutter page's card.
@Composable
private fun AlarmCard(
    alarm: Alarm,
    accent: Color,
    onToggle: () -> Unit,
    onSnooze: () -> Unit,
    onDelete: () -> Unit,
    onEdit: () -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    val dateTime = Instant.ofEpochMilli(alarm.date).atZone(ZoneId.systemDefault())

    Surface(
        modifier = Modifier
            .width(280.dp)
            .clickable(onClick = onEdit),
        shape = RoundedCornerShape(PlannerSpacing.CardRadius),
        color = scheme.surfaceVariant,
        border = androidx.compose.foundation.BorderStroke(
            1.dp,
            hairlineOn(scheme.surfaceVariant),
        ),
    ) {
        Column(
            Modifier.padding(PlannerSpacing.L),
            verticalArrangement = Arrangement.spacedBy(PlannerSpacing.S),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Switch(checked = alarm.isActive, onCheckedChange = { onToggle() })
                Spacer(Modifier.width(PlannerSpacing.S))
                Text(
                    "Enabled",
                    style = MaterialTheme.typography.bodyMedium,
                    color = scheme.onSurfaceVariant,
                    modifier = Modifier.weight(1f),
                )
                IconButton(onClick = onSnooze) {
                    // Refresh stands in for the clock icon: the app does not
                    // depend on material-icons-extended, where a clock lives.
                    Icon(Icons.Default.Refresh, contentDescription = "Snooze ${alarm.snoozeMinutes} min")
                }
                IconButton(onClick = onDelete) {
                    Icon(Icons.Default.Delete, contentDescription = "Delete")
                }
            }
            Text(
                dateTime.format(DateTimeFormatter.ofPattern("HH:mm")),
                style = MaterialTheme.typography.displaySmall.copy(
                    fontWeight = FontWeight.Bold,
                    color = if (alarm.isActive) scheme.onSurface else scheme.onSurfaceVariant,
                ),
            )
            Text(
                dateTime.format(DateTimeFormatter.ofPattern("EEEE d MMMM yyyy")),
                style = MaterialTheme.typography.titleSmall,
                color = scheme.onSurfaceVariant,
            )
            if (alarm.title.isNotBlank()) {
                Text(
                    alarm.title,
                    style = MaterialTheme.typography.titleMedium,
                    color = if (alarm.isActive) accent else scheme.onSurfaceVariant,
                )
            }
        }
    }
}

/// The create/edit dialog: date and time pickers, name and description
/// fields, and the active switch. Saving refuses an active alarm in the
/// past, exactly like the Dart page does.
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AlarmDialog(
    initial: Alarm?,
    onDismiss: () -> Unit,
    onSave: (Alarm) -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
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
        AlertDialog(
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
            text = { DatePicker(state = dateState) },
        )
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
            Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
                if (error != null) {
                    Text(error!!, style = MaterialTheme.typography.bodySmall, color = scheme.error)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.S)) {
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
                    minLines = 3,
                    maxLines = 5,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Switch(
                        checked = isActive,
                        onCheckedChange = {
                            isActive = it
                            error = null
                        },
                    )
                    Spacer(Modifier.width(PlannerSpacing.S))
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
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Cancel") }
        },
    )
}
