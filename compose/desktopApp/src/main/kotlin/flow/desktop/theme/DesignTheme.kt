package flow.desktop.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import flow.core.Brightness
import flow.core.DesignPalette
import flow.core.Designs
import flow.core.settings.FlowSettings

// Spacing and radius tokens from docs/design-system.md. Kotlin mirror of the
// Dart `plannerSpace*` / `plannerCardRadius` values so screens never sprinkle
// magic dp numbers around.
object PlannerSpacing {
    val XS: Dp = 4.dp
    val S: Dp = 8.dp
    val M: Dp = 12.dp
    val L: Dp = 16.dp
    val XL: Dp = 24.dp
    val XXL: Dp = 32.dp

    /// plannerCardRadius: every card in the app.
    val CardRadius: Dp = 18.dp

    /// plannerPillRadius for pills and segmented controls. The Dart value is
    /// not ported yet; a radius big enough to round any control fully is the
    /// safe stand-in until it is.
    val PillRadius: Dp = 999.dp
}

// Design.kt carries no text/on-canvas token, so text colours are derived here.
// The design system fixes one brightness per design, but some curated
// palettes pair a Dark brightness with a light canvas (e.g. "amoled" ships a
// white canvas), so the readable choice is taken from the canvas' actual
// luminance instead of the brightness flag. These are the two inks the
// Phase 3 skeleton already used; they become real tokens once the Dart
// `tokens.text` / `tokens.textMuted` values are ported into core.
private val DarkInk = Color(0xFF0F172A)
private val LightInk = Color(0xFFF1F5F9)

/// Dark text on a light surface, light text on a dark one.
fun textOn(surface: Color): Color {
    val luma = 0.2126 * surface.red + 0.7152 * surface.green + 0.0722 * surface.blue
    return if (luma > 0.5f) DarkInk else LightInk
}

fun textOn(canvas: ULong): Color = textOn(Color(canvas.toLong()))

/// The hairline separator/border colour. The Dart `tokens.hairline` is not
/// ported into Design.kt yet, so it is a faint wash of the on-canvas ink.
fun hairlineOn(surface: Color): Color = textOn(surface).copy(alpha = 0.16f)

/// Parses "#RRGGBB" into an opaque ARGB ULong. Falls back to the stored
/// default when the value is malformed, mirroring FlowSettings.normalisedColor
/// dropping bad input rather than crashing the window.
private fun parseHex(value: String, fallback: ULong): ULong {
    val hex = value.trim().removePrefix("#")
    if (hex.length != 6) return fallback
    return hex.toLongOrNull(16)?.let { 0xFF000000UL or it.toULong() } ?: fallback
}

/// The design a stored setting resolves to. The custom entry is not part of
/// Designs.all; it is built from the stored custom colours.
fun resolveDesign(settings: FlowSettings): DesignPalette {
    if (settings.design != Designs.customId) return Designs.forId(settings.design)
    // Gaps, noted for the report: Design.kt has no custom entry and the
    // design system only says "custom designs render light", so the custom
    // palette gets a neutral light canvas and card. Only primary and accent
    // are user-editable today; canvas/card follow if the custom picker grows.
    return DesignPalette(
        id = Designs.customId,
        primary = parseHex(settings.customPrimary, 0xFF35CDEFUL),
        secondary = parseHex(settings.customAccent, 0xFF35EF53UL),
        canvas = 0xFFF8FAFCUL,
        card = 0xFFFFFFFFUL,
        brightness = Brightness.Light,
    )
}

/// Maps a design onto a Material3 colour scheme. canvas -> background and
/// surface, card -> surfaceVariant, the design's primary/secondary win their
/// slots, and brightness picks the light or dark base. Text and hairline
/// colours are derived per surface because Design.kt carries no text token.
fun designToMaterial(design: DesignPalette): ColorScheme {
    val canvas = Color(design.canvas.toLong())
    val card = Color(design.card.toLong())
    val ink = textOn(canvas)
    val base = if (design.brightness == Brightness.Light) {
        lightColorScheme()
    } else {
        darkColorScheme()
    }
    return base.copy(
        background = canvas,
        onBackground = ink,
        surface = canvas,
        onSurface = ink,
        surfaceVariant = card,
        onSurfaceVariant = ink.copy(alpha = 0.6f), // tokens.textMuted stand-in
        primary = Color(design.primary.toLong()),
        onPrimary = textOn(Color(design.primary.toLong())),
        secondary = Color(design.secondary.toLong()),
        onSecondary = textOn(Color(design.secondary.toLong())),
        outline = hairlineOn(canvas),
    )
}