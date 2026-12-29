import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_leap/material_leap.dart';

import 'package:flow/src/generated/i18n/app_localizations.dart';

import 'package:flow/ui/planner/theme/planner_palettes.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';

/// The old fixed charcoal dark surfaces and the classic cyan design are gone.
///
/// Every design now lives in the curated palette list, so one list drives the
/// whole app in both brightnesses.

/// Name of the design the user builds from two colours they pick themselves.
///
/// It is a name like any other design's, so it travels through the same
/// settings key and the same onboarding chips; what makes it different is that
/// the colours behind it come from [FlowCustomColors] rather than from
/// [FlexColor.schemesList].
const kCustomDesign = 'custom';

/// The two colours a custom design is built from: the main colour that carries
/// the interface, and the accent that marks what is interactive.
class FlowCustomColors {
  final Color primary;
  final Color accent;

  const FlowCustomColors(this.primary, this.accent);
}

/// Default main and accent colours of the custom design, as the `#RRGGBB`
/// strings the settings store.
///
/// Chosen to be the classic design's own colours, so a user who switches to
/// custom and touches nothing sees the app they already had rather than a
/// surprise.
const kCustomDefaultPrimaryHex = '#35CDEF';
const kCustomDefaultAccentHex = '#35EF53';

/// Parses a `#RRGGBB` the settings store, falling back to [fallback] when the
/// value is missing or not a six-digit hex colour.
Color parseHexColor(String hex, Color fallback) {
  final trimmed = hex.trim();
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(trimmed)) return fallback;
  return Color(int.parse(trimmed.substring(1), radix: 16) + 0xFF000000);
}

/// The defaults above as colours, derived from the hex strings so there is only
/// one place the numbers live.
final Color kCustomDefaultPrimary = parseHexColor(
  kCustomDefaultPrimaryHex,
  const Color(0xFF35CDEF),
);
final Color kCustomDefaultAccent = parseHexColor(
  kCustomDefaultAccentHex,
  const Color(0xFF35EF53),
);

/// The colours the settings hold, with the defaults standing in for anything
/// unparseable so a half-written setting cannot leave the app colourless.
FlowCustomColors customColorsFromSettings(
  String primaryHex,
  String accentHex,
) => FlowCustomColors(
  parseHexColor(primaryHex, kCustomDefaultPrimary),
  parseHexColor(accentHex, kCustomDefaultAccent),
);

/// The gradients a design may ask for, carried on the theme so any surface can
/// pick one up without knowing which design is active.
///
/// [primary] is null for every built-in design and for a custom design with the
/// gradient switched off, which is what lets callers tell "no gradient wanted"
/// apart from "gradient wanted but not loaded" without a second flag.
class FlowGradients extends ThemeExtension<FlowGradients> {
  final LinearGradient? primary;

  const FlowGradients({this.primary});

  /// What a theme carries when nobody asked for a gradient.
  static const FlowGradients none = FlowGradients();

  @override
  FlowGradients copyWith({LinearGradient? primary}) =>
      FlowGradients(primary: primary ?? this.primary);

  @override
  FlowGradients lerp(ThemeExtension<FlowGradients>? other, double t) =>
      other is FlowGradients && t >= 0.5 ? other : this;
}

/// Sweeps the custom design's two colours across a surface.
LinearGradient customDesignGradient(FlowCustomColors colors) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [colors.primary, colors.accent],
);

/// A full colour scheme built from the two colours the user picked.
///
/// Delegating to FlexColorScheme's own factory is what keeps the result usable:
/// it derives the containers, the error colours and the light and dark
/// variants, so a picked pair behaves like a built-in design instead of only
/// tinting a button.
FlexSchemeColor customFlexSchemeColor(FlowCustomColors colors, bool dark) =>
    FlexSchemeColor.from(
      primary: colors.primary,
      secondary: colors.accent,
      brightness: dark ? Brightness.dark : Brightness.light,
    );

/// The brightness a design paints in. The custom design always renders
/// light: its colours are the user's own, and a fixed brightness keeps the
/// design the single appearance control.
Brightness designBrightness(String name) => name == kCustomDesign
    ? Brightness.light
    : plannerPaletteFor(name).brightness;

/// Whether a design paints dark.
bool isDarkDesign(String name) =>
    designBrightness(name) == Brightness.dark;

ThemeData getThemeData(
  String name, [
  VisualDensity? density,
  ColorScheme? overridden,
  bool highContrast = false,
  FlowCustomColors? customColors,
  bool customGradient = false,
]) {
  // Brightness is a property of the design itself, never a caller choice.
  final dark = isDarkDesign(name);
  final color = name == kCustomDesign && customColors != null
      ? customFlexSchemeColor(customColors, dark)
      : getFlexThemeColor(name);
  // The surfaces of this design: the palette's own canvas and card, or the
  // default tokens for a custom design, whose colours the user owns.
  final surfaces = name == kCustomDesign
      ? plannerSurfaces(brightness: Brightness.light)
      : plannerTokensFor(name);
  final override = overridden != null && name.isEmpty;
  ThemeData theme;
  if (dark) {
    theme = FlexThemeData.dark(
      colors: override ? null : color,
      colorScheme: override ? overridden : null,
      useMaterial3: true,
      appBarElevation: 2,
      fontFamily: 'PlusJakartaSans',
      visualDensity: density,
      darkIsTrueBlack: highContrast,
    );
    // High contrast keeps pure black; every other dark surface uses the
    // design's own canvas and card, and the steps between them are blends of
    // the canvas and the text colour, so every palette stays readable.
    final base = highContrast ? Colors.black : surfaces.canvas;
    final cardColor = highContrast ? base : surfaces.card;
    final border = highContrast
        ? const Color(0xFF3A3F4A)
        : surfaces.hairline;
    final textTheme = theme.textTheme.apply(
      bodyColor: surfaces.text,
      displayColor: surfaces.text,
    );
    theme = theme.copyWith(
      scaffoldBackgroundColor: base,
      textTheme: textTheme,
      colorScheme: theme.colorScheme.copyWith(
        surface: base,
        surfaceDim: base,
        surfaceBright: base,
        surfaceContainerLowest: highContrast ? base : base,
        surfaceContainerLow: highContrast
            ? base
            : Color.alphaBlend(
                surfaces.text.withValues(alpha: 0.04),
                base,
              ),
        surfaceContainer: highContrast ? base : cardColor,
        surfaceContainerHigh: highContrast
            ? base
            : Color.alphaBlend(
                surfaces.text.withValues(alpha: 0.07),
                base,
              ),
        surfaceContainerHighest: highContrast
            ? base
            : Color.alphaBlend(
                surfaces.text.withValues(alpha: 0.11),
                base,
              ),
        onSurface: surfaces.text,
        onSurfaceVariant: surfaces.textMuted,
        outlineVariant: highContrast ? null : border,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: theme.colorScheme.primary.withValues(alpha: 0.18),
      ),
      dividerColor: border,
      dividerTheme: DividerThemeData(color: border),
    );
  } else {
    theme = FlexThemeData.light(
      colors: override ? null : color,
      colorScheme: override ? overridden : null,
      useMaterial3: true,
      appBarElevation: 0.5,
      fontFamily: 'PlusJakartaSans',
      visualDensity: density,
      lightIsWhite: highContrast,
    );
  }
  // The Planner surface layer is applied here, in this file, and not from the
  // Planner library, because this file's `ThemeData` is material_ui's fork while
  // the Planner library's is Flutter's. The values come from the design's own
  // tokens, computed above, which is what keeps one source of truth for the
  // colour, the spacing and the radius.
  final result = theme.copyWith(
    tabBarTheme: const TabBarThemeData(tabAlignment: TabAlignment.center),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: defaultDropdownInputDecorationTheme(),
    ),
    sliderTheme: theme.sliderTheme.copyWith(year2023: false),
    scaffoldBackgroundColor: surfaces.canvas,
    colorScheme: theme.colorScheme.copyWith(
      surface: surfaces.canvas,
      surfaceDim: surfaces.canvas,
      surfaceBright: surfaces.canvas,
      surfaceContainerLowest: surfaces.canvas,
      surfaceContainerLow: surfaces.card,
      surfaceContainer: surfaces.card,
      surfaceContainerHigh: surfaces.card,
      surfaceContainerHighest: surfaces.card,
      onSurface: surfaces.text,
      onSurfaceVariant: surfaces.textMuted,
      outlineVariant: surfaces.hairline,
    ),
    // One card shape for the whole app, and a hairline rather than a shadow
    // so a card is read by its edge and not by a cast shadow.
    cardTheme: CardThemeData(
      color: surfaces.card,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(plannerCardRadius)),
        side: BorderSide(color: surfaces.hairline),
      ),
    ),
    dividerTheme: DividerThemeData(color: surfaces.hairline),
    // The iOS/macOS control language, set once for every screen: accent-
    // tinted switches when on, pill segmented controls, pill chips with a
    // hairline edge.
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? surfaces.accent
            : surfaces.hairline,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      thumbColor: WidgetStateProperty.all(surfaces.card),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: plannerWash(surfaces.accent, alpha: 0.18),
        selectedForegroundColor: surfaces.accent,
        side: BorderSide(color: surfaces.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(plannerPillRadius),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(plannerPillRadius),
      ),
      side: BorderSide(color: surfaces.hairline),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: surfaces.canvas,
      foregroundColor: surfaces.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
  );

  // A gradient is requested only by a custom design that asked for one. It is
  // published as a theme extension so any surface that draws itself can pick it
  // up.
  //
  // The app bar is deliberately not painted from here. An AppBar takes its
  // background as a colour and paints the bar itself, so the only way to give
  // it a gradient is a widget in its `flexibleSpace` — and `AppBarThemeData` has
  // no such field, so there is nothing to set from the theme. The surfaces that
  // can take a gradient read it from the extension instead, which is why this is
  // an extension and not another parameter.
  final gradient =
      name == kCustomDesign && customGradient && customColors != null
      ? customDesignGradient(customColors)
      : null;
  if (gradient == null) return result;
  return result.copyWith(
    // Existing extensions are carried over, because the theme belongs to the
    // widget libraries too and dropping theirs would break their own theming.
    extensions: [
      ...result.extensions.values,
      FlowGradients(primary: gradient),
    ],
  );
}

InputDecorationTheme defaultDropdownInputDecorationTheme() {
  return const InputDecorationTheme(filled: true);
}

FlexSchemeColor getFlexThemeColor(String name) =>
    plannerPaletteFor(name).scheme(designBrightness(name));

/// The design names the pickers offer: the seven curated palettes, then the
/// custom design.
List<String> getThemes() {
  return [
    ...plannerPalettes.map((palette) => palette.id),
    kCustomDesign,
  ];
}

/// Name of a design as the user is shown it.
///
/// Palette ids are proper nouns and read the same in both languages. Only the
/// custom design is localised, so a screen that lists them does not mix
/// "Anpassad" with "Sakura".
String designDisplayName(BuildContext context, String name) => switch (name) {
  kCustomDesign => AppLocalizations.of(context).customTheme,
  _ => name.toDisplayString(),
};

const EdgeInsets settingsCardMargin = EdgeInsets.all(8);
const EdgeInsets settingsCardPadding = EdgeInsets.all(16);
const EdgeInsets settingsCardTitlePadding = EdgeInsets.only(
  left: 12,
  top: 8,
  right: 12,
);
