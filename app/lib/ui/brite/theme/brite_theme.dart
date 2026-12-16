/// Brite design tokens: colour, spacing, radius and type.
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
/// a card reads as an object that sits on the canvas without a shadow.
const Color briteCanvasLight = Color(0xFFF7F8FA);
const Color briteCanvasDark = Color(0xFF121316);

/// Card surface in each brightness.
const Color briteCardLight = Color(0xFFFFFFFF);
const Color briteCardDark = Color(0xFF1B1E24);

/// Hairline border that marks a card edge.
///
/// One pixel, not more: a heavier line reads as a frame, which is the look the
/// redesign replaces.
const Color briteHairlineLight = Color(0xFFE4E7EC);
const Color briteHairlineDark = Color(0xFF2A2E36);

/// Text that carries an item name, and text that only describes it.
const Color briteTextLight = Color(0xFF121316);
const Color briteTextLightMuted = Color(0xFF5B6270);
const Color briteTextDark = Color(0xFFF4F6F8);
const Color briteTextDarkMuted = Color(0xFF9AA3B2);

/// Soft pastel accents, shared by both brightnesses.
///
/// A pastel is used as a wash. It is never used as a text colour on its own
/// canvas, because a wash needs the token text above it for contrast.
const Color briteMint = Color(0xFF9FD8C4);
const Color britePeach = Color(0xFFF7C9A6);
const Color briteSky = Color(0xFFA9CDEE);
const Color briteLavender = Color(0xFFC7BEEF);
const Color briteRose = Color(0xFFF2B8C6);
const Color briteSand = Color(0xFFEADFC4);

/// Radius of every raised card.
///
/// Eighteen pixels is the whole card radius vocabulary. A smaller radius is
/// used only by an inline chip or a checkbox, which are objects inside a card.
const double briteCardRadius = 18;
const double briteChipRadius = 10;
const double briteCheckboxRadius = 8;

/// Spacing scale. A screen picks one of these and never invents a number.
const double briteSpaceXs = 4;
const double briteSpaceS = 8;
const double briteSpaceM = 12;
const double briteSpaceL = 16;
const double briteSpaceXl = 24;
const double briteSpaceXxl = 32;

/// Width of a slide-over inspector on a wide screen.
const double briteInspectorWidth = 320;

/// Colour tokens that a design carries on the theme.
///
/// The tokens are held as a [ThemeExtension], so a widget reads them through
/// `Theme.of(context).extension<BriteColors>()` and follows the brightness the
/// user picked. A widget that keeps its own palette stops following it.
class BriteColors extends ThemeExtension<BriteColors> {
  const BriteColors({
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
  });

  /// The canvas a card sits on.
  final Color canvas;

  /// The card surface.
  final Color card;

  /// The one-pixel card edge.
  final Color hairline;

  /// Text that carries a name.
  final Color text;

  /// Text that only describes.
  final Color textMuted;

  /// Soft pastel accents, used as a wash behind a category or a priority.
  final Color mint;
  final Color peach;
  final Color sky;
  final Color lavender;
  final Color rose;
  final Color sand;

  /// The single interactive colour, and the text drawn on it.
  final Color accent;
  final Color onAccent;

  /// The tokens for a dark theme.
  const BriteColors.dark()
    : canvas = briteCanvasDark,
      card = briteCardDark,
      hairline = briteHairlineDark,
      text = briteTextDark,
      textMuted = briteTextDarkMuted,
      mint = briteMint,
      peach = britePeach,
      sky = briteSky,
      lavender = briteLavender,
      rose = briteRose,
      sand = briteSand,
      accent = briteLavender,
      onAccent = briteCanvasDark;

  /// The tokens for a light theme.
  const BriteColors.light()
    : canvas = briteCanvasLight,
      card = briteCardLight,
      hairline = briteHairlineLight,
      text = briteTextLight,
      textMuted = briteTextLightMuted,
      mint = briteMint,
      peach = britePeach,
      sky = briteSky,
      lavender = briteLavender,
      rose = briteRose,
      sand = briteSand,
      accent = const Color(0xFF6C5CE7),
      onAccent = briteCardLight;

  /// The accents in the order a picker offers them.
  ///
  /// A picker reads this list, so an accent added here becomes available
  /// everywhere with no second change.
  List<Color> get accents => <Color>[mint, peach, sky, lavender, rose, sand];

  @override
  BriteColors copyWith({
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
  }) => BriteColors(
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
  );

  @override
  BriteColors lerp(ThemeExtension<BriteColors>? other, double t) {
    if (other is! BriteColors) return this;
    return BriteColors(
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
    );
  }
}

/// Reads the Brite tokens off the theme, and never fails.
///
/// A screen that runs outside the Brite theme still gets the token set its own
/// brightness asks for, because a missing extension must not take the screen
/// down and must not paint it in the wrong palette either.
BriteColors briteColorsOf(BuildContext context) {
  final extension = Theme.of(context).extension<BriteColors>();
  if (extension != null) return extension;
  return Theme.of(context).brightness == Brightness.dark
      ? const BriteColors.dark()
      : const BriteColors.light();
}

/// Paints [base] as a low-opacity wash on a card.
///
/// The pastel accents are strong on their own. The wash is what lets a card
/// carry a category colour without the text on it losing its contrast.
Color briteWash(Color base, {double alpha = 0.16}) =>
    base.withValues(alpha: alpha);

/// The text colour to use above a wash.
///
/// A wash keeps the canvas contrast of its own brightness, so the text above a
/// wash is the token text and never the accent.
Color briteTextOnWash(BuildContext context) => briteColorsOf(context).text;
