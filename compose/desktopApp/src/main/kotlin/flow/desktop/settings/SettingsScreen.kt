package flow.desktop.settings

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusEvent
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import flow.core.DesignPalette
import flow.core.Designs
import flow.core.settings.FlowSettings
import flow.desktop.theme.PlannerSpacing
import flow.desktop.theme.hairlineOn
import flow.desktop.theme.resolveDesign
import flow.desktop.theme.textOn
import uniffi.flow_core.helloWorld

// The screen is presentation only: every value it shows and every change it
// makes goes through the injected [SettingsStoreHolder], so tests can point
// the screen at their own file and assert what lands on disk.

// Version string for the About section. Gradle does not hand build-time
// values to the running app yet, so this repeats
// desktopApp/build.gradle.kts' packageVersion until it does.
private const val APP_VERSION = "6.0.0"

private val HEX = Regex("^#[0-9A-Fa-f]{6}$")

@Composable
fun SettingsScreen(holder: SettingsStoreHolder) {
    val settings = holder.settings
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = PlannerSpacing.L, vertical = PlannerSpacing.L),
        verticalArrangement = Arrangement.spacedBy(PlannerSpacing.XL),
    ) {
        // Screen title: large, tight tracking, per docs/design-system.md.
        // PlusJakartaSans would set this in the theme; the font is not
        // available to the Compose app yet, so the default font stands in.
        Text(
            "Settings",
            style = MaterialTheme.typography.headlineMedium.copy(
                fontSize = 32.sp,
                fontWeight = FontWeight.Bold,
                letterSpacing = (-0.6).sp,
            ),
        )

        Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
            SectionHeader("Appearance")
            LazyRow(
                horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
            ) {
                items(Designs.all.size + 1) { index ->
                    if (index < Designs.all.size) {
                        val design = Designs.all[index]
                        DesignPreviewCard(
                            design = design,
                            selected = settings.design == design.id,
                            gradient = false,
                            onSelect = { holder.update { it.copy(design = design.id) } },
                        )
                    } else {
                        // The custom card previews the stored custom colours
                        // live, so editing a hex value repaints it at once.
                        val custom = resolveDesign(settings)
                        DesignPreviewCard(
                            design = custom,
                            selected = settings.design == Designs.customId,
                            gradient = settings.customGradient,
                            onSelect = { holder.update { it.copy(design = Designs.customId) } },
                        )
                    }
                }
            }
        }

        if (settings.design == Designs.customId) {
            Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
                SectionHeader("Custom colors")
                CustomColorsSection(holder, settings)
            }
        }

        Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
            SectionHeader("General")
            GeneralSection(holder, settings)
        }

        Column(verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
            SectionHeader("About")
            AboutSection()
        }
    }
}

@Composable
private fun SectionHeader(title: String) {
    Text(
        title,
        style = MaterialTheme.typography.titleSmall.copy(
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        ),
    )
}

/// The preview card: the design's own canvas as background, its primary as
/// the accent header strip, its colours as swatches, a check when selected.
@Composable
private fun DesignPreviewCard(
    design: DesignPalette,
    selected: Boolean,
    gradient: Boolean,
    onSelect: () -> Unit,
) {
    val canvas = Color(design.canvas.toLong())
    val card = Color(design.card.toLong())
    val primary = Color(design.primary.toLong())
    val secondary = Color(design.secondary.toLong())
    val ink = textOn(canvas)
    val shape = RoundedCornerShape(PlannerSpacing.CardRadius)
    Column(
        modifier = Modifier
            .width(150.dp)
            .clip(shape)
            .background(canvas)
            .border(
                // A selected card earns a primary border instead of the
                // hairline; the check alone is too quiet at thumbnail size.
                width = if (selected) 2.dp else 1.dp,
                color = if (selected) primary else hairlineOn(canvas),
                shape = shape,
            )
            .clickable(onClick = onSelect)
            .padding(PlannerSpacing.M),
        verticalArrangement = Arrangement.spacedBy(PlannerSpacing.S),
    ) {
        Box(
            Modifier
                .fillMaxWidth()
                .height(24.dp)
                .clip(RoundedCornerShape(2.dp)) // accent bars use the 2 radius
                .background(
                    // Both branches share the brush overload: with the
                    // gradient off the second stop is the primary itself,
                    // which paints a flat strip.
                    Brush.linearGradient(listOf(primary, if (gradient) secondary else primary)),
                ),
        )
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                design.id,
                color = ink,
                style = MaterialTheme.typography.bodySmall,
                maxLines = 1,
                modifier = Modifier.weight(1f),
            )
            if (selected) {
                Icon(
                    Icons.Default.Check,
                    contentDescription = "Selected design",
                    tint = primary,
                    modifier = Modifier.size(18.dp),
                )
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.XS)) {
            listOf(primary, secondary, card, ink).forEach { swatch ->
                Box(
                    Modifier
                        .size(16.dp)
                        .clip(RoundedCornerShape(4.dp))
                        .background(swatch)
                        .border(1.dp, hairlineOn(canvas), RoundedCornerShape(4.dp)),
                )
            }
        }
    }
}

@Composable
private fun CustomColorsSection(holder: SettingsStoreHolder, settings: FlowSettings) {
    SectionCard {
        Row(horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M)) {
            ColorFieldRow(
                title = "Primary",
                stored = settings.customPrimary,
                fallback = FlowSettings.DEFAULT_CUSTOM_PRIMARY,
            ) { hex -> holder.update { it.copy(customPrimary = hex) } }
            ColorFieldRow(
                title = "Accent",
                stored = settings.customAccent,
                fallback = FlowSettings.DEFAULT_CUSTOM_ACCENT,
            ) { hex -> holder.update { it.copy(customAccent = hex) } }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("Gradient header", style = MaterialTheme.typography.bodyMedium)
                Text(
                    "Blend the primary into the accent on the accent strip.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            Switch(
                checked = settings.customGradient,
                onCheckedChange = { on -> holder.update { it.copy(customGradient = on) } },
            )
        }
    }
}

/// A hex colour field. Editing happens in a local buffer so a half-typed
/// colour never reaches the store; on focus loss the value is normalised the
/// Dart way (upper-cased when valid, default when malformed or empty).
@Composable
private fun RowScope.ColorFieldRow(
    title: String,
    stored: String,
    fallback: String,
    onCommit: (String) -> Unit,
) {
    var text by remember(stored) { mutableStateOf(stored) }
    val malformed = text.trim().isNotEmpty() && !HEX.matches(text.trim())
    OutlinedTextField(
        value = text,
        onValueChange = { text = it },
        label = { Text(title) },
        singleLine = true,
        isError = malformed,
        supportingText = {
            Text(
                if (malformed) "Use #RRGGBB" else "Hex colour, e.g. #35CDEF",
                color = if (malformed) {
                    MaterialTheme.colorScheme.error
                } else {
                    MaterialTheme.colorScheme.onSurfaceVariant
                },
            )
        },
        modifier = Modifier
            .weight(1f)
            .onFocusEvent { focused ->
                // onFocusEvent hands out a FocusState, not a Boolean, so the
                // focus-loss check reads its isFocused flag.
                if (!focused.isFocused) {
                    val committed = FlowSettings.normalizedColor(text).ifEmpty { fallback }
                    onCommit(committed)
                    text = committed
                }
            },
    )
}

@Composable
private fun GeneralSection(holder: SettingsStoreHolder, settings: FlowSettings) {
    val isWindows = System.getProperty("os.name").lowercase().contains("windows")
    SectionCard {
        SettingRow("Language") {
            DropdownField(
                selectedLabel = when (settings.locale) {
                    "en" -> "English"
                    else -> "Svenska"
                },
                options = listOf("English" to "en", "Svenska" to "sv"),
                onSelect = { code -> holder.update { it.copy(locale = code) } },
            )
        }
        SettingRow("Start of week") {
            DropdownField(
                selectedLabel = weekLabel(settings.startOfWeek),
                // Pairs are (label, value) like DropdownField expects; the
                // day number rides along as the value.
                options = (0..6).map { weekLabel(it) to it },
                onSelect = { day -> holder.update { it.copy(startOfWeek = day) } },
            )
        }
        SettingRow("Density") {
            DropdownField(
                selectedLabel = settings.density.replaceFirstChar { it.uppercase() },
                options = listOf(
                    "system" to "system",
                    "compact" to "compact",
                    "comfortable" to "comfortable",
                    "standard" to "standard",
                    "expanded" to "expanded",
                ),
                onSelect = { value -> holder.update { it.copy(density = value) } },
            )
        }
        SwitchRow(
            title = "High contrast",
            checked = settings.highContrast,
            onCheckedChange = { on -> holder.update { it.copy(highContrast = on) } },
        )
        SwitchRow(
            title = "Native title bar",
            checked = settings.nativeTitleBar,
            // Only Windows can host the native title bar today; the switch
            // stays visible but inert elsewhere so the setting is discoverable.
            enabled = isWindows,
            subtitle = if (isWindows) null else "Available on Windows only.",
            onCheckedChange = { on -> holder.update { it.copy(nativeTitleBar = on) } },
        )
        SwitchRow(
            title = "Notifications",
            checked = settings.notificationsEnabled,
            onCheckedChange = { on -> holder.update { it.copy(notificationsEnabled = on) } },
        )
    }
}

private fun weekLabel(day: Int): String = when (day) {
    1 -> "Tuesday"
    2 -> "Wednesday"
    3 -> "Thursday"
    4 -> "Friday"
    5 -> "Saturday"
    6 -> "Sunday"
    else -> "Monday"
}

@Composable
private fun AboutSection() {
    SectionCard {
        Text("Flow", style = MaterialTheme.typography.titleMedium)
        Text(
            "Version $APP_VERSION",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        // The Rust core may be absent (no native lib on this machine), so the
        // call is guarded and its failure is shown as plain metadata.
        val rust = remember { runCatching { helloWorld() } }
        Text(
            "Rust core: ${rust.getOrNull() ?: "not loaded"}",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

/// One settings card: card colour, hairline border, planner card radius.
@Composable
private fun SectionCard(content: @Composable ColumnScope.() -> Unit) {
    val scheme = MaterialTheme.colorScheme
    Surface(
        shape = RoundedCornerShape(PlannerSpacing.CardRadius),
        color = scheme.surfaceVariant,
        border = BorderStroke(1.dp, hairlineOn(scheme.surface)),
    ) {
        Column(
            Modifier.padding(PlannerSpacing.L),
            verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
            content = content,
        )
    }
}

@Composable
private fun SettingRow(title: String, subtitle: String? = null, trailing: @Composable () -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.bodyMedium)
            if (subtitle != null) {
                Text(
                    subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
        trailing()
    }
}

@Composable
private fun SwitchRow(
    title: String,
    checked: Boolean,
    enabled: Boolean = true,
    subtitle: String? = null,
    onCheckedChange: (Boolean) -> Unit,
) {
    SettingRow(title, subtitle) {
        Switch(checked = checked, enabled = enabled, onCheckedChange = onCheckedChange)
    }
}

/// A small bordered button that opens a menu of options. The design system's
/// pill segmented control is not ported to Compose yet, so dropdowns stand
/// in for the multi-option rows.
@Composable
private fun <T> DropdownField(
    selectedLabel: String,
    options: List<Pair<String, T>>,
    onSelect: (T) -> Unit,
) {
    var expanded by remember { mutableStateOf(false) }
    val scheme = MaterialTheme.colorScheme
    Box {
        Surface(
            shape = RoundedCornerShape(4.dp), // input detail radius
            color = scheme.surface,
            border = BorderStroke(1.dp, hairlineOn(scheme.surface)),
            modifier = Modifier
                .width(180.dp)
                .clickable { expanded = true },
        ) {
            Text(
                selectedLabel,
                Modifier.padding(horizontal = PlannerSpacing.M, vertical = PlannerSpacing.S),
                style = MaterialTheme.typography.bodyMedium,
            )
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            options.forEach { (label, value) ->
                DropdownMenuItem(
                    text = { Text(label) },
                    onClick = {
                        onSelect(value)
                        expanded = false
                    },
                )
            }
        }
    }
}