package flow.desktop.onboarding

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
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
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Email
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import flow.core.DesignPalette
import flow.core.Designs
import flow.core.settings.FlowSettings
import flow.desktop.settings.SettingsStoreHolder
import flow.desktop.schools.GtcClass
import flow.desktop.schools.GtcClassListClient
import flow.desktop.schools.Skola24Class
import flow.desktop.schools.Skola24ClassListClient
import flow.desktop.theme.PlannerSpacing
import flow.desktop.theme.hairlineOn
import flow.desktop.theme.resolveDesign
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

// First-run setup: language and appearance, the two steps the desktop app
// can serve today.
//
// The Dart flow also has GTC and Skola24 class steps and an Android-only
// notification permission step. The desktop build has no GTC/Skola24 client
// yet and no permission prompt to show, so those steps are left out rather
// than faked; every step here can also be changed later in Settings, like
// the Dart flow says.

/// The onboarding wizard. Shown while `onboardingCompleted` is false; the
/// last action (Next on the last step, or Skip) marks onboarding done.
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun OnboardingScreen(holder: SettingsStoreHolder) {
    val settings = holder.settings
    // Welcome, language, GTC class, Skola24 class, notifications, appearance.
    val stepCount = 6
    var step by remember { mutableStateOf(0) }

    fun finish() {
        holder.update { it.copy(onboardingCompleted = true) }
    }

    Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(modifier = Modifier.fillMaxSize()) {
            Box(
                Modifier
                    .weight(1f)
                    .fillMaxWidth(),
                contentAlignment = Alignment.Center,
            ) {
                when (step) {
                    0 -> WelcomeStep()
                    1 -> LanguageStep(holder, settings)
                    2 -> GtcClassStep(holder, settings)
                    3 -> Skola24ClassStep(holder, settings)
                    4 -> NotificationsStep(holder, settings)
                    else -> AppearanceStep(holder, settings)
                }
            }
            Row(
                Modifier
                    .fillMaxWidth()
                    .padding(PlannerSpacing.L),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                TextButton(onClick = { if (step > 0) step-- }, enabled = step > 0) {
                    Text("Back")
                }
                Spacer(Modifier.weight(1f))
                TextButton(onClick = { finish() }) { Text("Skip") }
                Spacer(Modifier.width(PlannerSpacing.S))
                Button(onClick = { if (step == stepCount - 1) finish() else step++ }) {
                    Text(if (step == stepCount - 1) "Start using Flow" else "Next")
                }
            }
        }
    }
}

/// One wizard step: an icon in an accent wash disc, a title, a description
/// and the step's content, matching the Dart `_StepScaffold`.
@Composable
private fun StepScaffold(
    title: String,
    description: String,
    icon: ImageVector,
    content: @Composable () -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    val accent = scheme.primary
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(PlannerSpacing.XL),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(PlannerSpacing.L),
    ) {
        // The step icon sits in an accent wash disc, the shape every
        // interactive mark in the app takes.
        Box(
            Modifier
                .size(80.dp)
                .clip(CircleShape)
                .background(accent.copy(alpha = 0.18f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, contentDescription = null, tint = accent, modifier = Modifier.size(40.dp))
        }
        Text(
            title,
            style = MaterialTheme.typography.headlineSmall.copy(
                fontWeight = FontWeight.Bold,
                letterSpacing = (-0.6).sp,
            ),
            color = scheme.onSurface,
            textAlign = TextAlign.Center,
        )
        Text(
            description,
            style = MaterialTheme.typography.bodyMedium,
            color = scheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        content()
    }
}

@Composable
private fun WelcomeStep() {
    StepScaffold(
        title = "Welcome to Flow",
        description = "Flow keeps your calendar, tasks and notes together. Let's set up the things that matter to you.",
        icon = Icons.Default.CheckCircle,
    ) {
        Text(
            "Your schedule, all in one place",
            style = MaterialTheme.typography.titleMedium,
            color = MaterialTheme.colorScheme.onSurface,
            textAlign = TextAlign.Center,
        )
    }
}

/// The language step. The desktop UI renders English strings for now; the
/// choice is stored like the Dart app stores it so the settings stay in sync.
@Composable
private fun LanguageStep(holder: SettingsStoreHolder, settings: FlowSettings) {
    StepScaffold(
        title = "Choose your language",
        description = "Language",
        icon = Icons.Default.Info,
    ) {
        // Named in their own language, like the Dart step's LocaleNames.
        for ((code, name) in listOf("en" to "English", "sv" to "Svenska")) {
            Row(
                Modifier
                    .fillMaxWidth()
                    .clickable { holder.update { it.copy(locale = code) } }
                    .padding(vertical = PlannerSpacing.S),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                RadioButton(
                    selected = settings.locale == code,
                    onClick = { holder.update { it.copy(locale = code) } },
                )
                Text(name, style = MaterialTheme.typography.bodyLarge)
            }
        }
    }
}

/// The GTC class step. The class list is fetched once when the step opens,
/// mirroring the Dart step's eager load; the choice is stored with the Dart
/// `gtcClassCode` key.
@Composable
private fun GtcClassStep(holder: SettingsStoreHolder, settings: FlowSettings) {
    val scheme = MaterialTheme.colorScheme
    var loading by remember { mutableStateOf(true) }
    var error by remember { mutableStateOf<String?>(null) }
    var classes by remember { mutableStateOf(emptyList<GtcClass>()) }
    LaunchedEffect(Unit) {
        val result = withContext(Dispatchers.IO) {
            runCatching { GtcClassListClient.fetchClasses() }
        }
        result.onSuccess { list ->
            classes = list.sortedBy { it.displayName.lowercase() }
        }
        result.onFailure { error = it.message ?: "Could not load classes." }
        loading = false
    }
    StepScaffold(
        title = "Import your class schedule",
        description = "Pick the class whose test schedule should be imported. You can change this later under Settings > Test schedule.",
        // DateRange stands in for the Dart list-checks icon: the app does not
        // depend on material-icons-extended.
        icon = Icons.Default.DateRange,
    ) {
        Text(
            "Optional - you can also import a schedule later.",
            style = MaterialTheme.typography.bodySmall,
            color = scheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        when {
            loading -> CircularProgressIndicator(Modifier.padding(PlannerSpacing.XL))
            error != null -> Text(
                error!!,
                style = MaterialTheme.typography.bodySmall,
                color = scheme.error,
                textAlign = TextAlign.Center,
            )
            classes.isEmpty() -> Text(
                "No classes are currently available.",
                style = MaterialTheme.typography.bodySmall,
                color = scheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
            )
            else -> for (item in classes) {
                RadioRow(
                    selected = settings.gtcClassCode == item.code,
                    title = item.displayName,
                    onSelect = { holder.update { it.copy(gtcClassCode = item.code) } },
                )
            }
        }
    }
}

/// The Skola24 class step, same shape as the GTC step. The Dart step stores
/// the group name, so this one does too.
@Composable
private fun Skola24ClassStep(holder: SettingsStoreHolder, settings: FlowSettings) {
    val scheme = MaterialTheme.colorScheme
    var loading by remember { mutableStateOf(true) }
    var error by remember { mutableStateOf<String?>(null) }
    var classes by remember { mutableStateOf(emptyList<Skola24Class>()) }
    LaunchedEffect(Unit) {
        val result = withContext(Dispatchers.IO) {
            runCatching { Skola24ClassListClient.fetchClasses() }
        }
        result.onSuccess { list ->
            classes = list.sortedBy { it.groupName.lowercase() }
        }
        result.onFailure { error = it.message ?: "Could not load classes." }
        loading = false
    }
    StepScaffold(
        title = "Import your timetable",
        description = "Pick the class whose Skola24 timetable should be imported, or enter a personal ID later to see one person's schedule. You can change this under Settings > GTC & GTG.",
        // Refresh stands in for the Dart calendar-blank icon: the app does not
        // depend on material-icons-extended.
        icon = Icons.Default.Refresh,
    ) {
        when {
            loading -> CircularProgressIndicator(Modifier.padding(PlannerSpacing.XL))
            error != null -> Text(
                error!!,
                style = MaterialTheme.typography.bodySmall,
                color = scheme.error,
                textAlign = TextAlign.Center,
            )
            classes.isEmpty() -> Text(
                "No classes are currently available.",
                style = MaterialTheme.typography.bodySmall,
                color = scheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
            )
            else -> for (item in classes) {
                RadioRow(
                    selected = settings.skola24ClassCode == item.groupName,
                    title = item.groupName,
                    onSelect = { holder.update { it.copy(skola24ClassCode = item.groupName) } },
                )
            }
        }
    }
}

/// The notifications step. The Dart step asks the Android operating system
/// for the notification permission in the same movement; desktop has no
/// permission prompt, so the switch is the whole decision and the tray
/// scheduler carries it from there.
@Composable
private fun NotificationsStep(holder: SettingsStoreHolder, settings: FlowSettings) {
    StepScaffold(
        title = "Notifications",
        description = "Let Flow tell you before a lesson or an event starts. You can change this at any time in Settings.",
        icon = Icons.Default.Notifications,
    ) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Switch(
                checked = settings.notificationsEnabled,
                onCheckedChange = { enabled ->
                    holder.update { it.copy(notificationsEnabled = enabled) }
                },
            )
            Spacer(Modifier.width(PlannerSpacing.S))
            Text(
                "Deliver reminders",
                style = MaterialTheme.typography.bodyMedium,
            )
        }
        Text(
            "On desktop, reminders appear as system notifications while Flow is open.",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
    }
}

/// One radio row: the selection dot plus its label, the same shape the Dart
/// steps use.
@Composable
private fun RadioRow(
    selected: Boolean,
    title: String,
    onSelect: () -> Unit,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .clickable(onClick = onSelect)
            .padding(vertical = PlannerSpacing.S),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        RadioButton(selected = selected, onClick = onSelect)
        Text(title, style = MaterialTheme.typography.bodyLarge)
    }
}
/// The appearance step: the design picker, the same decision Settings makes,
/// so the first screen the user sees already wears their choice.
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun AppearanceStep(holder: SettingsStoreHolder, settings: FlowSettings) {
    val scheme = MaterialTheme.colorScheme
    StepScaffold(
        title = "Pick your look",
        description = "Choose how Flow should look. You can change this later under Settings > Personalization.",
        icon = Icons.Default.Star,
    ) {
        Text("Design", style = MaterialTheme.typography.titleSmall)
        FlowRow(
            horizontalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
            verticalArrangement = Arrangement.spacedBy(PlannerSpacing.M),
        ) {
            for (design in Designs.all) {
                OnboardingDesignCard(
                    design = design,
                    selected = settings.design == design.id,
                    onSelect = { holder.update { it.copy(design = design.id) } },
                )
            }
            // The custom card previews the stored custom colours, the same
            // way the Settings screen does.
            val custom = resolveDesign(settings)
            OnboardingDesignCard(
                design = custom,
                selected = settings.design == Designs.customId,
                onSelect = { holder.update { it.copy(design = Designs.customId) } },
            )
        }
    }
}

/// A compact design preview: the design's own canvas as background, its
/// name, and an accent ring when selected.
@Composable
private fun OnboardingDesignCard(
    design: DesignPalette,
    selected: Boolean,
    onSelect: () -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    val canvas = Color(design.canvas.toLong())
    val primary = Color(design.primary.toLong())
    Surface(
        modifier = Modifier
            .size(width = 120.dp, height = 80.dp)
            .clip(RoundedCornerShape(PlannerSpacing.M))
            .clickable(onClick = onSelect),
        shape = RoundedCornerShape(PlannerSpacing.M),
        color = canvas,
        border = BorderStroke(
            if (selected) 2.dp else 1.dp,
            if (selected) scheme.primary else hairlineOn(canvas),
        ),
    ) {
        Column(
            Modifier.padding(PlannerSpacing.S),
            verticalArrangement = Arrangement.SpaceBetween,
        ) {
            Box(
                Modifier
                    .size(16.dp)
                    .clip(CircleShape)
                    .background(primary),
            )
            Text(
                design.id,
                style = MaterialTheme.typography.labelMedium,
                color = flow.desktop.theme.textOn(canvas),
            )
        }
    }
}