package flow.desktop.tasks

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.Checkbox
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import flow.core.DesignPalette
import flow.data.SchoolLinkKind
import flow.data.SchoolTask
import flow.desktop.theme.PlannerSpacing
import flow.desktop.theme.hairlineOn
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

// Presentation only: every mutation goes through [TasksHolder], and the
// trimming/sorting semantics live in [flow.data.TaskStore], never here.

/// The Tasks screen: an add row, then one row per task with a done toggle,
/// the title, due date, notes preview, link chip and a delete action.
@Composable
fun TasksScreen(holder: TasksHolder, design: DesignPalette) {
    // Reading tasks here subscribes this composition to the holder, so every
    // add/toggle/remove re-renders the screen without extra plumbing.
    val tasks = holder.tasks
    val scheme = MaterialTheme.colorScheme
    // Reading `design` here makes the screen re-render when the picked
    // design changes, because FlowApp recomposes and passes the new palette.
    val primary = Color(design.primary.toLong())
    var draft by remember { mutableStateOf("") }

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
                "Tasks",
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold,
                    letterSpacing = (-0.6).sp,
                ),
                color = primary,
            )
            // The Dart page always offers clear-completed; here it only shows
            // when there is something to clear, matching the intent of the
            // cubit's early return.
            if (tasks.any { it.done }) {
                TextButton(onClick = { holder.clearCompleted() }) {
                    Text("Clear completed")
                }
            }
        }

        // The add row: one text field, submit on Enter or the + button. The
        // cubit trims before adding and the store trims too (defence in
        // depth); an all-whitespace draft is simply dropped here.
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.S),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            OutlinedTextField(
                value = draft,
                onValueChange = { draft = it },
                modifier = Modifier
                    .weight(1f)
                    .widthIn(max = 640.dp),
                placeholder = { Text("Add a task…") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                keyboardActions = KeyboardActions(
                    onDone = { submitDraft(draft) { title -> holder.add(title) }?.let { draft = "" } },
                ),
            )
            IconButton(
                onClick = {
                    submitDraft(draft) { title -> holder.add(title) }?.let { draft = "" }
                },
            ) {
                Icon(Icons.Default.Add, contentDescription = "Add task")
            }
        }

        if (tasks.isEmpty()) {
            // Empty state: one muted line, the same treatment the dashboard
            // sections use for "nothing here".
            Text(
                "No tasks yet. Add one above.",
                style = MaterialTheme.typography.bodyMedium,
                color = scheme.onSurfaceVariant,
            )
        } else {
            // Hairline separators between rows, per the design system.
            tasks.forEachIndexed { index, task ->
                if (index > 0) {
                    HorizontalDivider(color = hairlineOn(scheme.background))
                }
                TaskRow(task, holder)
            }
        }
    }
}

/// Trims [draft] and hands it to [add] when it is not blank. Returns the
/// trimmed title so the caller knows to clear the field.
private fun submitDraft(draft: String, add: (String) -> Unit): String? {
    val title = draft.trim()
    if (title.isEmpty()) return null
    add(title)
    return title
}

/// One task row: done toggle, title/due/notes/link chip, delete action.
@Composable
private fun TaskRow(task: SchoolTask, holder: TasksHolder) {
    val scheme = MaterialTheme.colorScheme
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = PlannerSpacing.S),
        horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Checkbox(
            checked = task.done,
            onCheckedChange = { holder.toggle(task.id) },
        )
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XS),
        ) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.S),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    task.title,
                    style = MaterialTheme.typography.bodyLarge,
                    // Done tasks read as struck-through and muted, the same
                    // cue the Dart page uses.
                    textDecoration = if (task.done) TextDecoration.LineThrough else null,
                    color = if (task.done) scheme.onSurfaceVariant else scheme.onSurface,
                )
                if (task.linkKind != SchoolLinkKind.NONE) {
                    LinkChip(task)
                }
            }
            Row(
                horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.S),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    dueLabel(task.dueAt),
                    style = MaterialTheme.typography.bodySmall,
                    color = if (task.done) scheme.onSurfaceVariant else scheme.primary,
                )
                val notes = task.notes.trim()
                if (notes.isNotEmpty()) {
                    Text(
                        notes,
                        style = MaterialTheme.typography.bodySmall,
                        color = scheme.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
        IconButton(onClick = { holder.remove(task.id) }) {
            Icon(Icons.Default.Delete, contentDescription = "Delete ${task.title}")
        }
    }
}

/// The lesson/test chip shown when a task is attached to school work. The
/// Dart page shows the linked title as subtitle text; the chip folds the
/// kind label and the title into one compact element.
@Composable
private fun LinkChip(task: SchoolTask) {
    val scheme = MaterialTheme.colorScheme
    val label = when (task.linkKind) {
        SchoolLinkKind.LESSON -> "Lesson"
        SchoolLinkKind.TEST -> "Test"
        // NONE never reaches here (the caller checks), but the when must be
        // exhaustive; no chip is the right answer for no link.
        SchoolLinkKind.NONE -> return
    }
    Surface(
        shape = RoundedCornerShape(PlannerSpacing.PillRadius),
        color = Color.Transparent,
        // Hairline outline, per the design system's switch/card treatment.
        border = BorderStroke(width = 1.dp, color = hairlineOn(scheme.background)),
    ) {
        Text(
            if (task.linkTitle.isBlank()) label else "$label · ${task.linkTitle}",
            style = MaterialTheme.typography.labelSmall,
            color = scheme.onSurfaceVariant,
            modifier = Modifier.padding(
                horizontal = PlannerSpacing.S,
                vertical = PlannerSpacing.XS,
            ),
        )
    }
}

/// The due date line: the instant's local date, or "No due date" when unset.
/// The stored instant is UTC; the user reads their own local date, the same
/// conversion Dart's DateTime does implicitly.
private fun dueLabel(dueAt: Instant?): String {
    if (dueAt == null) return "No due date"
    val localDate = dueAt.atZone(ZoneId.systemDefault()).toLocalDate()
    return localDate.format(DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM))
}