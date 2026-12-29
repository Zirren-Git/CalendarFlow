package flow.core

/// The one brightness a design paints in. Ported from the Flutter palette
/// model: a design is the appearance control, so there is no user-facing
/// light/dark switch. See docs/design-system.md in the repo root.
enum class Brightness { Light, Dark }

/// One curated design: its colours and the one brightness it paints in.
/// Colours are ARGB, the same way Compose reads them.
data class DesignPalette(
    val id: String,
    val primary: ULong,
    val secondary: ULong,
    val canvas: ULong,
    val card: ULong,
    val brightness: Brightness,
)

/// The curated designs, in the order the pickers show them: light first,
/// then dark. Values mirror planner_palettes.dart exactly; that Dart file
/// stays the reference until the Flutter app is retired.
object Designs {
    const val defaultId = "warmWhite"
    const val customId = "custom"

    val all: List<DesignPalette> = listOf(
        DesignPalette(
            id = "warmWhite",
            primary = 0xFFB4552DUL,
            secondary = 0xFF8A7A5CUL,
            canvas = 0xFFFAF5EEUL,
            card = 0xFFFFFDF9UL,
            brightness = Brightness.Light,
        ),
        DesignPalette(
            id = "cool",
            primary = 0xFF3D6BA8UL,
            secondary = 0xFF5C8A5CUL,
            canvas = 0xFFF3F6FAUL,
            card = 0xFFFFFFFFUL,
            brightness = Brightness.Light,
        ),
        DesignPalette(
            id = "sakura",
            primary = 0xFFD45A93UL,
            secondary = 0xFF9A7BB5UL,
            canvas = 0xFFFFF4F7UL,
            card = 0xFFFFFFFFUL,
            brightness = Brightness.Light,
        ),
        DesignPalette(
            id = "babyBlue",
            primary = 0xFF3F8FCFUL,
            secondary = 0xFF57B8A5UL,
            canvas = 0xFFEFF7FEUL,
            card = 0xFFFFFFFFUL,
            brightness = Brightness.Light,
        ),
        DesignPalette(
            id = "amoled",
            primary = 0xFF3A82FFUL,
            secondary = 0xFF22C55EUL,
            canvas = 0xFFFFFFFFUL,
            card = 0xFFF6F7F9UL,
            brightness = Brightness.Dark,
        ),
        DesignPalette(
            id = "graphite",
            primary = 0xFF6E7B8BUL,
            secondary = 0xFF8FA3B8UL,
            canvas = 0xFFF1F2F4UL,
            card = 0xFFFFFFFFUL,
            brightness = Brightness.Dark,
        ),
        DesignPalette(
            id = "midnight",
            primary = 0xFF5C7CFAUL,
            secondary = 0xFF38BDF8UL,
            canvas = 0xFFF1F4FBUL,
            card = 0xFFFFFFFFUL,
            brightness = Brightness.Dark,
        ),
    )

    /// The palette a stored design name resolves to. An unknown name, the
    /// empty value and a retired name all resolve to the default, so a
    /// stored setting can never leave the app colourless.
    fun forId(id: String): DesignPalette =
        all.firstOrNull { it.id == id } ?: all.first { it.id == defaultId }
}
