package flow.desktop.dashboard

import java.time.format.DateTimeFormatter
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import flow.core.DesignPalette
import flow.data.CalendarItemRecord
import flow.data.NoteRecord
import flow.desktop.theme.PlannerSpacing
import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId

// The screen is presentation only: the split into day buckets happens in
// [AppDataHolder], and this file only lays out what the snapshot holds.

/// How many upcoming items the section shows before it says "+N more".
private const val UpcomingLimit = 5

@Composable
fun DashboardScreen(holder: AppDataHolder, design: DesignPalette) {
    // Reading the snapshot here subscribes this composition to it, so
    // holder.refresh() re-renders the screen without extra plumbing.
    val snapshot = holder.snapshot
    val primary = Color(design.primary.toLong())
    val scheme = MaterialTheme.colorScheme
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(PlannerSpacing.XL),
        verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XL),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            // The hour is read fresh on every recomposition; it only refreshes
            // when something else re-composes the screen, which is fine for a
            // greeting. A ticking clock would need a LaunchedEffect timer.
            Text(
                greeting(),
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontWeight = FontWeight.Bold,
                    letterSpacing = (-0.6).sp,
                ),
                color = primary,
            )
            IconButton(onClick = { holder.refresh() }) {
                Icon(Icons.Default.Refresh, contentDescription = "Refresh")
            }
        }

        Section("Today") {
            if (snapshot.today.isEmpty()) {
                EmptyLine("Nothing on today's schedule.")
            }
            snapshot.today.forEach { CalendarItemRow(it, primary) }
        }

        Section("Upcoming") {
            val upcoming = snapshot.upcoming.take(UpcomingLimit)
            if (upcoming.isEmpty()) {
                EmptyLine("Nothing coming up.")
            }
            upcoming.forEach { CalendarItemRow(it, primary) }
            val extra = snapshot.upcoming.size - upcoming.size
            if (extra > 0) {
                Text(
                    "+$extra more",
                    style = MaterialTheme.typography.bodySmall,
                    color = scheme.onSurfaceVariant,
                )
            }
        }

        Section("Notes") {
            if (snapshot.notes.isEmpty()) {
                EmptyLine("No notes yet.")
            }
            snapshot.notes.forEach { NoteRow(it) }
        }
    }
}

/// One titled block: the section title, then either the rows or an empty line.
@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
        Text(
            title,
            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
        )
        content()
    }
}

/// The muted line shown while a section has nothing to show.
@Composable
private fun EmptyLine(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
}

@Composable
private fun CalendarItemRow(item: CalendarItemRecord, accentFallback: Color) {
    // IntrinsicSize lets the accent bar stretch to the row's real height.
    Row(
        modifier = Modifier.height(IntrinsicSize.Min),
        horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier
                .width(4.dp)
                .fillMaxHeight()
                .clip(RoundedCornerShape(PlannerSpacing.PillRadius))
                .background(accentColor(item, accentFallback)),
        )
        Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XS)) {
            Text(
                item.name.ifBlank { "(untitled)" },
                style = MaterialTheme.typography.bodyLarge,
            )
            val time = timeLabel(item)
            if (time.isNotEmpty()) {
                Text(
                    time,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            if (item.location.isNotBlank()) {
                Text(
                    item.location,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

@Composable
private fun NoteRow(note: NoteRecord) {
    Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XS)) {
        Text(
            note.name.ifBlank { "(untitled)" },
            style = MaterialTheme.typography.bodyLarge,
        )
        val description = note.description?.trim().orEmpty()
        if (description.isNotEmpty()) {
            Text(
                description,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

/// "Good morning/afternoon/evening", picked by the local hour.
private fun greeting(): String = when (LocalTime.now().hour) {
    in 0..11 -> "Good morning"
    in 12..17 -> "Good afternoon"
    else -> "Good evening"
}

/// The item's time line: "All day" when it spans whole local days from
/// midnight to midnight, otherwise the local "HH:mm" start and end. Empty
/// when the item has no start to show a time for.
private fun timeLabel(item: CalendarItemRecord): String {
    val start = item.start ?: return ""
    val zone = ZoneId.systemDefault()
    val timeFormat = DateTimeFormatter.ofPattern("HH:mm")
    val startAt = Instant.ofEpochMilli(start).atZone(zone)
    val end = item.end
    if (end != null) {
        val endAt = Instant.ofEpochMilli(end).atZone(zone)
        val startOfDay = startAt.toLocalDate().atStartOfDay(zone).toInstant()
        val endOfDay = endAt.toLocalDate().plusDays(1).atStartOfDay(zone).toInstant()
        if (startAt.toInstant() == startOfDay && endAt.toInstant() == endOfDay) {
            return "All day"
        }
        return "${startAt.format(timeFormat)}â€“${endAt.format(timeFormat)}"
    }
    return startAt.format(timeFormat)
}

/// The category accent bar colour. A stored per-item hex colour wins; then a
/// small map for the categories the app knows from its migrations ('exam',
/// 'lesson', plus a couple of common ones); the design's primary closes the
/// ladder, so an item is never without an accent.
private fun accentColor(item: CalendarItemRecord, fallback: Color): Color {
    val hex = item.color?.trim()?.removePrefix("#")
    if (hex != null && hex.length == 6) {
        return parseHexColor(hex) ?: fallback
    }
    return when (item.category.lowercase()) {
        "exam" -> Color(0xFFF97316)
        "lesson" -> Color(0xFF35CDEF)
        "work" -> Color(0xFF8B5CF6)
        "personal" -> Color(0xFF35EF53)
        else -> fallback
    }
}

/// Parses "RRGGBB" the same tolerant way the design theme does: anything
/// malformed falls back to the caller's colour instead of throwing.
private fun parseHexColor(hex: String): Color? = try {
    Color(hex.toLong(16).toULong() or 0xFF000000UL)
} catch (_: NumberFormatException) {
    null
}