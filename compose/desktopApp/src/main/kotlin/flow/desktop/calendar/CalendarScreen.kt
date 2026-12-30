package flow.desktop.calendar

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.ArrowForward
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import flow.core.DesignPalette
import flow.data.CalendarItemRecord
import flow.desktop.dashboard.AppDataHolder
import flow.desktop.theme.PlannerSpacing
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.util.Locale
import kotlin.math.ceil

// The screen is presentation only: it reads calendarItems through
// [AppDataHolder] and keeps every bit of state (which month is shown, which
// day is selected) in composition, matching the TaskStore-style rule that
// screens never own data or storage logic.

/// The month calendar. [startOfWeek] is the settings value: 0 = Monday
/// through 6 = Sunday, the same convention SettingsScreen.weekLabel uses.
@Composable
fun CalendarScreen(holder: AppDataHolder, design: DesignPalette, startOfWeek: Int) {
    // Reading the snapshot subscribes this composition to it, so a
    // holder.refresh() re-runs the query below and the grid re-renders.
    val snapshot = holder.snapshot
    val accent = Color(design.primary.toLong())
    val scheme = MaterialTheme.colorScheme

    // One read of the table, re-keyed on the holder's state. Simple on
    // purpose: the table is small, so grouping in memory beats pagination.
    val items = remember(snapshot) { holder.calendarItems.all() }
    // Bucket by the local day the item starts on. Items without a start
    // have no day to sit on, exactly like the dashboard's Today split.
    val itemsByDay: Map<LocalDate, List<CalendarItemRecord>> = remember(items) {
        val zone = ZoneId.systemDefault()
        items
            .filter { it.start != null }
            .groupBy { Instant.ofEpochMilli(it.start!!).atZone(zone).toLocalDate() }
    }

    var visibleMonth by remember { mutableStateOf(YearMonth.now()) }
    var selectedDay by remember { mutableStateOf<LocalDate?>(LocalDate.now()) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(PlannerSpacing.XL),
        verticalArrangement = Arrangement.spacedBy(PlannerSpacing.L),
    ) {
        MonthHeader(
            month = visibleMonth,
            onPrevious = { visibleMonth = visibleMonth.minusMonths(1) },
            onNext = { visibleMonth = visibleMonth.plusMonths(1) },
            onToday = {
                visibleMonth = YearMonth.now()
                selectedDay = LocalDate.now()
            },
        )

        MonthGrid(
            month = visibleMonth,
            startOfWeek = startOfWeek,
            itemsByDay = itemsByDay,
            accent = accent,
            selectedDay = selectedDay,
            onSelect = { selectedDay = it },
        )

        SelectedDaySection(
            day = selectedDay,
            items = selectedDay?.let { itemsByDay[it].orEmpty() }.orEmpty(),
            accent = accent,
        )
    }
}

/// Month title plus prev/next arrows and a "Today" jump. The arrows are
/// core-icon ArrowBack/ArrowForward because the app does not depend on
/// material-icons-extended (where Today/Event/CalendarMonth would live).
@Composable
private fun MonthHeader(
    month: YearMonth,
    onPrevious: () -> Unit,
    onNext: () -> Unit,
    onToday: () -> Unit,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            month.format(DateTimeFormatter.ofPattern("MMMM yyyy")),
            style = MaterialTheme.typography.headlineMedium.copy(
                fontWeight = FontWeight.Bold,
                letterSpacing = (-0.6).sp,
            ),
        )
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = onPrevious) {
                Icon(Icons.Default.ArrowBack, contentDescription = "Previous month")
            }
            IconButton(onClick = onNext) {
                Icon(Icons.Default.ArrowForward, contentDescription = "Next month")
            }
            // Secondary action, so a text button per the design system's
            // "never two filled buttons in one row" rule.
            TextButton(onClick = onToday) { Text("Today") }
        }
    }
}

/// The 7-column month grid. Cells are plain boxes in fixed-height rows
/// rather than a LazyVerticalGrid: a month is at most 6 rows, so a lazy
/// grid would add nothing and complicate the per-cell decorations.
@Composable
private fun MonthGrid(
    month: YearMonth,
    startOfWeek: Int,
    itemsByDay: Map<LocalDate, List<CalendarItemRecord>>,
    accent: Color,
    selectedDay: LocalDate?,
    onSelect: (LocalDate) -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    // Settings normalises the value, but clamp anyway so a stray 99 cannot
    // throw out of DayOfWeek.of.
    val start = startOfWeek.coerceIn(0, 6)
    val firstOfMonth = month.atDay(1)
    // How many leading cells belong to the previous month: DayOfWeek.value
    // runs Monday=1..Sunday=7, so shift by the chosen start day.
    val leading = (firstOfMonth.dayOfWeek.value - 1 - start + 7) % 7
    val totalCells = leading + month.lengthOfMonth()
    val rowCount = ceil(totalCells / 7.0).toInt()
    val today = LocalDate.now()

    Surface(
        shape = RoundedCornerShape(PlannerSpacing.CardRadius),
        color = scheme.surfaceVariant,
        border = BorderStroke(1.dp, scheme.outline), // hairline per design system
    ) {
        Column(
            modifier = Modifier.padding(PlannerSpacing.M),
            verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XS),
        ) {
            // Weekday headers, ordered from the settings' start day.
            Row(modifier = Modifier.fillMaxWidth()) {
                for (column in 0 until 7) {
                    val day = DayOfWeek.of(((start + column) % 7) + 1)
                    Box(Modifier.weight(1f)) {
                        Text(
                            day.getDisplayName(TextStyle.SHORT, Locale.getDefault()),
                            style = MaterialTheme.typography.bodySmall,
                            color = scheme.onSurfaceVariant,
                            modifier = Modifier.align(Alignment.Center),
                        )
                    }
                }
            }
            for (row in 0 until rowCount) {
                Row(modifier = Modifier.fillMaxWidth()) {
                    for (column in 0 until 7) {
                        val index = row * 7 + column
                        // Walk from the first of the month backwards by the
                        // leading cells, then forward cell by cell.
                        val date = firstOfMonth.minusDays((leading - index).toLong())
                        DayCell(
                            date = date,
                            inMonth = YearMonth.from(date) == month,
                            isToday = date == today,
                            isSelected = date == selectedDay,
                            itemCount = itemsByDay[date]?.size ?: 0,
                            onClick = { onSelect(date) },
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }
        }
    }
}

/// One day cell: number, accent ring for today, accent fill when selected,
/// muted when the day belongs to the neighbouring month, and a small count
/// under days that have items.
@Composable
private fun DayCell(
    date: LocalDate,
    inMonth: Boolean,
    isToday: Boolean,
    isSelected: Boolean,
    itemCount: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val scheme = MaterialTheme.colorScheme
    val accent = scheme.primary
    // Grid cells get the design system's detail radius 6.
    val shape = RoundedCornerShape(6.dp)
    val contentColor = when {
        isSelected -> scheme.onPrimary
        inMonth -> scheme.onSurface
        else -> scheme.onSurfaceVariant
    }
    Column(
        modifier = modifier
            .padding(PlannerSpacing.XS)
            .clip(shape)
            // Today keeps its ring even when selected, the fill just joins it.
            .then(
                if (isToday) Modifier.border(2.dp, accent, shape) else Modifier
            )
            .background(if (isSelected) accent else Color.Transparent, shape)
            .clickable(onClick = onClick)
            .heightIn(min = 48.dp)
            .padding(PlannerSpacing.XS),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        Text(
            date.dayOfMonth.toString(),
            style = MaterialTheme.typography.bodyMedium,
            color = contentColor,
        )
        if (itemCount > 0) {
            // A small count under busy days; the accent reads fine on both
            // the card and the accent fill.
            Text(
                itemCount.toString(),
                style = MaterialTheme.typography.labelSmall,
                color = accent,
            )
        } else {
            // Spacer keeps empty and busy days the same height so rows align.
            Box(Modifier.height(PlannerSpacing.L))
        }
    }
}

/// The selected day's items, or the single muted "No items" line.
@Composable
private fun SelectedDaySection(
    day: LocalDate?,
    items: List<CalendarItemRecord>,
    accent: Color,
) {
    val scheme = MaterialTheme.colorScheme
    Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
        if (day != null) {
            Text(
                day.format(DateTimeFormatter.ofPattern("EEEE d MMMM")),
                style = MaterialTheme.typography.titleMedium.copy(
                    fontWeight = FontWeight.SemiBold,
                ),
            )
        }
        if (items.isEmpty()) {
            Text(
                "No items",
                style = MaterialTheme.typography.bodyMedium,
                color = scheme.onSurfaceVariant,
            )
        } else {
            items.forEach { ItemRow(it) }
        }
    }
}

/// One item row: leading category accent bar, time range or "All day",
/// name, location. Cancelled items get a strikethrough and muted ink.
@Composable
private fun ItemRow(item: CalendarItemRecord) {
    val scheme = MaterialTheme.colorScheme
    val cancelled = item.status.equals("cancelled", ignoreCase = true)
    val nameColor = if (cancelled) {
        scheme.onSurfaceVariant
    } else {
        scheme.onSurface
    }
    // IntrinsicSize lets the accent bar stretch to the row's real height,
    // the same trick the dashboard rows use.
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(IntrinsicSize.Min),
        horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier
                .width(4.dp)
                .fillMaxHeight()
                .clip(RoundedCornerShape(2.dp)) // detail radius 2 for accent bars
                .background(item.color?.let { parseHexColor(it.trim()) } ?: scheme.primary),
        )
        Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XS)) {
            Text(
                item.name.ifBlank { "(untitled)" },
                style = MaterialTheme.typography.bodyLarge,
                color = nameColor,
                textDecoration = if (cancelled) TextDecoration.LineThrough else null,
            )
            Text(
                item.timeRangeLabel(),
                style = MaterialTheme.typography.bodyMedium,
                color = scheme.onSurfaceVariant,
            )
            if (item.location.isNotBlank()) {
                Text(
                    item.location,
                    style = MaterialTheme.typography.bodySmall,
                    color = scheme.onSurfaceVariant,
                )
            }
        }
    }
}

/// "HH:mm–HH:mm" when start and end exist, "All day" when either is missing
/// (a grid day is keyed by start, so a missing start never reaches a row;
/// a missing end means the item shows no range).
private fun CalendarItemRecord.timeRangeLabel(): String {
    val start = this.start
    val end = this.end
    if (start == null || end == null) return "All day"
    val format = DateTimeFormatter.ofPattern("HH:mm")
    val zone = ZoneId.systemDefault()
    val startAt = Instant.ofEpochMilli(start).atZone(zone)
    val endAt = Instant.ofEpochMilli(end).atZone(zone)
    return "${startAt.format(format)}–${endAt.format(format)}"
}

/// Tolerant "RRGGBB" or "#RRGGBB" parse; malformed input returns null so
/// the caller falls back to the design primary instead of crashing, like
/// the dashboard's version.
private fun parseHexColor(hex: String): Color? {
    val clean = hex.removePrefix("#")
    if (clean.length != 6) return null
    return try {
        Color(clean.toLong(16).toULong() or 0xFF000000UL)
    } catch (_: NumberFormatException) {
        null
    }
}