/// Planner design tokens: colour, spacing, radius and type.
///
/// The values live here so a screen never hard-codes a colour, a radius or a
/// gap. A screen reads the tokens, which is what keeps the canvas low-contrast
/// and every card identical across the application.
///
/// No data model, storage rule or synchronization rule is touched by this
/// library. It is presentation only.
library;

import 'package:flutter/material.dart';

/// Canvas the application paints on.
///
/// The canvas is darker than a card in dark mode and lighter in light mode, so
/// a card reads as an object that sits on the canvas without a shadow. The
/// palette follows the sleek 2025 dark-ui pattern: a deep slate canvas, one
/// electric accent, and muted slate text.
const Color plannerCanvasLight = Color(0xFFF8FAFC);
const Color plannerCanvasDark = Color(0xFF0F172A);

/// Card surface in each brightness.
const Color plannerCardLight = Color(0xFFFFFFFF);
const Color plannerCardDark = Color(0xFF1E293B);

/// Hairline border that marks a card edge.
///
/// One pixel, not more: a heavier line reads as a frame, which is the look the
/// redesign replaces.
const Color plannerHairlineLight = Color(0xFFE2E8F0);
const Color plannerHairlineDark = Color(0xFF334155);

/// Text that carries an item name, and text that only describes it.
const Color plannerTextLight = Color(0xFF0F172A);
const Color plannerTextLightMuted = Color(0xFF64748B);
const Color plannerTextDark = Color(0xFFF1F5F9);
const Color plannerTextDarkMuted = Color(0xFF94A3B8);

/// Vivid accents, shared by both brightnesses.
///
/// The token names are the ones the first palette used; the colours are the
/// sleek set the 2025 dark-ui references settled on. An accent is used as a
/// low-alpha wash, never as a text colour on its own canvas, because a wash
/// needs the token text above it for contrast.
const Color plannerMint = Color(0xFF22C55E);
const Color plannerPeach = Color(0xFFF59E0B);
const Color plannerSky = Color(0xFF22D3EE);
const Color plannerLavender = Color(0xFF8B5CF6);
const Color plannerRose = Color(0xFFF43F5E);
const Color plannerSand = Color(0xFF14B8A6);

/// Primary interactive accent: electric blue on the dark canvas, a deeper
/// blue on the light canvas so the contrast holds.
const Color plannerElectricBlue = Color(0xFF3A82FF);
const Color plannerElectricBlueLight = Color(0xFF2563EB);

/// Text drawn on the primary accent.
const Color plannerOnAccent = Color(0xFFFFFFFF);
/// Radius of every raised card.
///
/// Eighteen pixels is the whole card radius vocabulary. A smaller radius is
/// used only by an inline chip or a checkbox, which are objects inside a card.
const double plannerCardRadius = 18;
const double plannerChipRadius = 10;
const double plannerCheckboxRadius = 8;

/// Spacing scale. A screen picks one of these and never invents a number.
const double plannerSpaceXs = 4;
const double plannerSpaceS = 8;
const double plannerSpaceM = 12;
const double plannerSpaceL = 16;
const double plannerSpaceXl = 24;
const double plannerSpaceXxl = 32;

/// Width of a slide-over inspector on a wide screen.
const double plannerInspectorWidth = 320;

/// Radius of a pill: a segmented control, a search field, a suggestion chip.
///
/// A pill is the control shape the iOS pass introduced. Only a control uses
/// it, so a card keeps [plannerCardRadius] and the two never mix.
const double plannerPillRadius = 999;

/// Vibrancy: the translucent surface behind a frosted bar.
///
/// A frosted bar paints this colour over a [BackdropFilter] blur. The alpha
/// is high enough that text on the bar keeps its contrast, and low enough
/// that the canvas below reads through it.
const Color plannerVibrantLight = Color(0xB8FFFFFF);
const Color plannerVibrantDark = Color(0xB81C1C1E);

/// Blur radius of a frosted bar, in logical pixels.
const double plannerVibrancySigma = 24;

/// The colour a card casts.
///
/// This design language casts a soft shadow instead of drawing a hairline
/// frame. The alpha stays low, so a card reads as raised and not stamped.
const Color plannerShadowLight = Color(0x14000000);
const Color plannerShadowDark = Color(0x59000000);

/// Motion.
///
/// One spring curve, shared by every animated value in the app, so a
/// selection pill, a checkbox and a dropped card all settle the same way. A
/// control point above one overshoots and comes back, which is what reads as
/// a spring rather than a glide.
const Curve plannerSpring = Cubic(0.17, 0.89, 0.32, 1.15);

/// How long a press animation runs, and how far a pressed target scales.
const Duration plannerPressDuration = Duration(milliseconds: 160);
const Duration plannerSelectionDuration = Duration(milliseconds: 320);
const Duration plannerRevealDuration = Duration(milliseconds: 260);
const double plannerPressScale = 0.97;

/// Type scale for page titles and module titles.
///
/// A page title is large, bold and tightly tracked. That is what separates a
/// page from the smaller muted module titles inside it.
const double plannerTitleSize = 32;
const double plannerModuleTitleSize = 13;

/// The two shadows a card can cast, and the helper that returns one.
///
/// [plannerShadows] returns the shadow a card casts at rest, and the wider,
/// darker shadow it casts while it is being dragged.
List<BoxShadow> plannerShadows(
  Color shadowColor, {
  bool lifted = false,
}) => lifted
    ? <BoxShadow>[
        BoxShadow(
          color: shadowColor,
          blurRadius: 40,
          offset: const Offset(0, 18),
          spreadRadius: 0,
        ),
        BoxShadow(
          color: shadowColor.withValues(alpha: shadowColor.a * 0.6),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ]
    : <BoxShadow>[
        BoxShadow(
          color: shadowColor,
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: shadowColor.withValues(alpha: shadowColor.a * 0.5),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

/// Colour tokens that a design carries on the theme.
///
/// The tokens are held as a [ThemeExtension], so a widget reads them through
/// `Theme.of(context).extension<PlannerColors>()` and follows the brightness the
/// user picked. A widget that keeps its own palette stops following it.
class PlannerColors extends ThemeExtension<PlannerColors> {
  const PlannerColors({
    required this.canvas,
    required this.card,
    required this.hairline,
    required this.text,
    required this.textMuted,
    required this.mint,
    required this.peach,
    required this.sky,
    required this.lavender,
    required this.rose,
    required this.sand,
    required this.accent,
    required this.onAccent,
    required this.vibrant,
    required this.shadow,
  });

  /// The canvas a card sits on.
  final Color canvas;

  /// The card surface.
  final Color card;

  /// The one-pixel list separator. A card edge is a shadow, not a hairline.
  final Color hairline;

  /// Text that carries a name.
  final Color text;

  /// Text that only describes.
  final Color textMuted;

  /// Vivid accents, used as a wash behind a category or a priority.
  final Color mint;
  final Color peach;
  final Color sky;
  final Color lavender;
  final Color rose;
  final Color sand;

  /// The single interactive colour, and the text drawn on it.
  final Color accent;
  final Color onAccent;

  /// The translucent surface behind a frosted bar.
  final Color vibrant;

  /// The colour a card casts.
  final Color shadow;

  /// The tokens for a dark theme.
  const PlannerColors.dark()
    : canvas = plannerCanvasDark,
      card = plannerCardDark,
      hairline = plannerHairlineDark,
      text = plannerTextDark,
      textMuted = plannerTextDarkMuted,
      mint = plannerMint,
      peach = plannerPeach,
      sky = plannerSky,
      lavender = plannerLavender,
      rose = plannerRose,
      sand = plannerSand,
      accent = plannerElectricBlue,
      onAccent = plannerOnAccent,
      vibrant = plannerVibrantDark,
      shadow = plannerShadowDark;

  /// The tokens for a light theme.
  const PlannerColors.light()
    : canvas = plannerCanvasLight,
      card = plannerCardLight,
      hairline = plannerHairlineLight,
      text = plannerTextLight,
      textMuted = plannerTextLightMuted,
      mint = plannerMint,
      peach = plannerPeach,
      sky = plannerSky,
      lavender = plannerLavender,
      rose = plannerRose,
      sand = plannerSand,
      accent = plannerElectricBlueLight,
      onAccent = plannerOnAccent,
      vibrant = plannerVibrantLight,
      shadow = plannerShadowLight;

  /// The accents in the order a picker offers them.
  ///
  /// A picker reads this list, so an accent added here becomes available
  /// everywhere with no second change.
  List<Color> get accents => <Color>[mint, peach, sky, lavender, rose, sand];

  @override
  PlannerColors copyWith({
    Color? canvas,
    Color? card,
    Color? hairline,
    Color? text,
    Color? textMuted,
    Color? mint,
    Color? peach,
    Color? sky,
    Color? lavender,
    Color? rose,
    Color? sand,
    Color? accent,
    Color? onAccent,
    Color? vibrant,
    Color? shadow,
  }) => PlannerColors(
    canvas: canvas ?? this.canvas,
    card: card ?? this.card,
    hairline: hairline ?? this.hairline,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    mint: mint ?? this.mint,
    peach: peach ?? this.peach,
    sky: sky ?? this.sky,
    lavender: lavender ?? this.lavender,
    rose: rose ?? this.rose,
    sand: sand ?? this.sand,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    vibrant: vibrant ?? this.vibrant,
    shadow: shadow ?? this.shadow,
  );

  @override
  PlannerColors lerp(ThemeExtension<PlannerColors>? other, double t) {
    if (other is! PlannerColors) return this;
    return PlannerColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      peach: Color.lerp(peach, other.peach, t)!,
      sky: Color.lerp(sky, other.sky, t)!,
      lavender: Color.lerp(lavender, other.lavender, t)!,
      rose: Color.lerp(rose, other.rose, t)!,
      sand: Color.lerp(sand, other.sand, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      vibrant: Color.lerp(vibrant, other.vibrant, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
  /// Two token sets are the same when they paint the same colours.
  ///
  /// Value equality is what lets a publisher of tokens, such as [PlannerTheme],
  /// compare them without holding an identity, because the app builds a token
  /// set from a constant per brightness.
  @override
  bool operator ==(Object other) =>
      other is PlannerColors &&
      other.canvas == canvas &&
      other.card == card &&
      other.hairline == hairline &&
      other.text == text &&
      other.textMuted == textMuted &&
      other.accent == accent &&
      other.onAccent == onAccent &&
      other.vibrant == vibrant &&
      other.shadow == shadow;

  @override
  int get hashCode => Object.hash(
    canvas,
    card,
    hairline,
    text,
    textMuted,
    accent,
    onAccent,
    vibrant,
    shadow,
  );

}

/// Reads the Planner tokens, and never fails.
///
/// A token set left on a Flutter theme wins when there is one, because that is
/// how a test or an embedder supplies its own. The app publishes its tokens
/// with [PlannerTheme] instead, because the theme it builds through `material_ui`
/// cannot carry a token set that extends Flutter's `ThemeExtension`. A screen
/// with neither still gets the token set its brightness asks for, so a missing
/// source of tokens never takes a screen down or paints it in the wrong
/// palette.
PlannerColors plannerColorsOf(BuildContext context) {
  final extension = Theme.of(context).extension<PlannerColors>();
  if (extension != null) return extension;
  final inherited = PlannerTheme.maybeOf(context);
  if (inherited != null) return inherited;
  return Theme.of(context).brightness == Brightness.dark
      ? const PlannerColors.dark()
      : const PlannerColors.light();
}


/// Paints [base] as a low-opacity wash on a card.
///
/// The vivid accents are strong on their own. The wash is what lets a card
/// carry a category colour without the text on it losing its contrast.
Color plannerWash(Color base, {double alpha = 0.16}) =>
    base.withValues(alpha: alpha);

/// The text colour to use above a wash.
///
/// A wash keeps the canvas contrast of its own brightness, so the text above a
/// wash is the token text and never the accent.
Color plannerTextOnWash(BuildContext context) => plannerColorsOf(context).text;
/// A stable accent for a named thing, such as a subject or a category.
///
/// The same name always maps to the same accent, so a subject keeps one colour
/// across the schedule, the calendar and the hub. The mapping is a simple hash
/// of the name into the accent list, so it needs no stored state and survives a
/// restart unchanged.
Color plannerAccentFor(String name, PlannerColors colors) {
  final accents = colors.accents;
  if (accents.isEmpty) return colors.lavender;
  if (name.isEmpty) return accents.first;
  var hash = 0;
  for (final codeUnit in name.codeUnits) {
    hash = (hash * 31 + codeUnit) & 0x7fffffff;
  }
  return accents[hash % accents.length];
}

/// The Planner token set a brightness resolves to.
///
/// The application builds its theme through `material_ui`, whose `ThemeData`
/// is a fork of Flutter's and whose `ThemeExtension` is a fork of Flutter's.
/// A token set that extends Flutter's `ThemeExtension` therefore cannot be
/// registered on that theme and cannot be read back from it. The tokens are
/// published by [PlannerTheme] instead, which is a Planner-owned inherited widget
/// that any library can read, and the surface values are applied to the theme
/// separately by the caller that owns the theme.
PlannerColors plannerSurfaces({required Brightness brightness}) =>
    brightness == Brightness.dark
    ? const PlannerColors.dark()
    : const PlannerColors.light();

/// Publishes the Planner colour tokens to the widgets below it.
///
/// This is what makes the tokens reachable at runtime. A widget reads them
/// with `plannerColorsOf`, which also accepts a token set left on a Flutter
/// theme, so a test that pumps a plain `MaterialApp` still works.
class PlannerTheme extends InheritedTheme {
  const PlannerTheme({super.key, required this.colors, required super.child});

  /// The tokens the subtree reads.
  final PlannerColors colors;

  /// The nearest token set, or null when this widget is not above [context].
  static PlannerColors? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlannerTheme>()?.colors;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      PlannerTheme(colors: colors, child: child);

  @override
  bool updateShouldNotify(PlannerTheme oldWidget) => colors != oldWidget.colors;
}
