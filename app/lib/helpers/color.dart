import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Perceived brightness a subject colour is fitted to on the dark surface.
///
/// Dark enough that the block does not glow against the obsidian base, and far
/// enough from the middle that white text on it clears 4.5:1.
const double _darkTargetLuminance = 0.16;

/// Perceived brightness a subject colour is fitted to on the light surface.
///
/// Pale enough to read as a tint rather than a solid block on a white page, and
/// far enough from the middle that black text on it clears 4.5:1.
const double _lightTargetLuminance = 0.62;

/// Fits a colour the school published for its own timetable to this app's
/// surface.
///
/// The school's colours are authored for a pale timetable viewer, where a block
/// that fills the frame still reads as that subject. Used raw here the same
/// block on this app's near-black dark surface glares: a fully saturated red
/// becomes neon rather than "matematik". That is a loudness problem, not an
/// identity problem, so it is fixed with colour theory rather than by dimming.
///
/// The hue is the subject's identity and nothing here touches it. What is fixed
/// is the colour's loudness, and it is measured in perceived brightness rather
/// than in HSL lightness: HSL lightness is not perceived lightness, because
/// yellow reads far brighter than blue at exactly the same HSL value. Targeting
/// the WCAG relative luminance instead, which is gamma-corrected and is the
/// measure contrast itself uses, moves the whole palette to one brightness at
/// once, and no per-hue correction is needed to explain it.
///
/// Saturation is pulled into a band that is rich without being fluorescent, so
/// a fully saturated block of a school's colour does not arrive here as one.
///
/// The map is a clamp into a band rather than a pull towards one value, so a
/// palette the school authored carefully keeps its own levels and only the
/// colours outside the band are brought in.
Color fitSurfaceColor(Color color, Brightness brightness) {
  final hsl = HSLColor.fromColor(color);
  final hue = hsl.hue;
  final saturation = hsl.saturation;

  // A colour the school published as a grey carries no hue to protect, so the
  // chroma stays at zero and only its brightness is placed on the surface.
  if (saturation < 0.0001) {
    return HSLColor.fromAHSL(
      1.0,
      hue,
      0,
      _lightnessForLuminance(hue, 0, _targetLuminance(brightness)),
    ).toColor();
  }

  final chroma = brightness == Brightness.dark
      ? _intoBand(saturation, 0.35, 0.58)
      : _intoBand(saturation, 0.40, 0.64);
  final lightness = _lightnessForLuminance(
    hue,
    chroma,
    _targetLuminance(brightness),
  );
  return HSLColor.fromAHSL(1.0, hue, chroma, lightness).toColor();
}

/// The brightness a subject colour is fitted to on [brightness]'s surface.
double _targetLuminance(Brightness brightness) => brightness == Brightness.dark
    ? _darkTargetLuminance
    : _lightTargetLuminance;

/// The lightness that lands [hue] and [saturation] on [targetLuminance].
///
/// Relative luminance rises with lightness for a fixed hue and saturation, so
/// the answer is found by a bisection rather than by a formula from a colour
/// space this app does not otherwise depend on. Twenty-four halves land within
/// one part in sixteen million, which is well past what an eye can separate.
double _lightnessForLuminance(
  double hue,
  double saturation,
  double targetLuminance,
) {
  var low = 0.0;
  var high = 1.0;
  for (var step = 0; step < 24; step++) {
    final mid = (low + high) / 2;
    final luma = relativeLuminance(
      HSLColor.fromAHSL(1.0, hue, saturation, mid).toColor(),
    );
    if (luma < targetLuminance) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return (low + high) / 2;
}

/// The foreground that stays readable on [background].
///
/// Derived from the background's own contrast rather than from the theme, so a
/// pale school colour drawn on the dark theme still gets a dark foreground. A
/// theme token cannot be used for this: `onSecondaryContainer` is the theme's
/// own colour for its own secondary container, and it is a light colour in the
/// dark theme, which is what left pale lesson blocks carrying light text on
/// them.
///
/// The two candidates are compared by the WCAG contrast ratio and the better
/// one wins, so the result is the most readable of the two rather than the
/// product of a luminance threshold that neither maximises nor explains.
Color onColorFor(Color background) {
  const light = Color(0xFFFFFFFF);
  const dark = Color(0xFF101014);
  return contrastRatio(background, light) >= contrastRatio(background, dark)
      ? light
      : dark;
}

/// Keeps [value] inside [lo] and [hi], leaving it alone when it is already
/// there.
double _intoBand(double value, double lo, double hi) =>
    value < lo ? lo : (value > hi ? hi : value);

/// The WCAG contrast ratio between two colours, from 1 to 21.
double contrastRatio(Color foreground, Color background) {
  final lightest = math.max(
    relativeLuminance(foreground),
    relativeLuminance(background),
  );
  final darkest = math.min(
    relativeLuminance(foreground),
    relativeLuminance(background),
  );
  return (lightest + 0.05) / (darkest + 0.05);
}

/// The WCAG relative luminance of [color]: 0 for black, 1 for white.
///
/// Each channel is linearised first, because the sRGB value a `Color` holds is
/// gamma-encoded and cannot be averaged directly.
double relativeLuminance(Color color) {
  double channel(int value) {
    final encoded = value / 255.0;
    return encoded <= 0.03928
        ? encoded / 12.92
        : math.pow((encoded + 0.055) / 1.055, 2.4).toDouble();
  }

  // Read from the packed value rather than from the channel getters, whose
  // types and deprecations have moved between Flutter releases.
  final packed = color.toARGB32();
  return 0.2126 * channel((packed >> 16) & 0xFF) +
      0.7152 * channel((packed >> 8) & 0xFF) +
      0.0722 * channel(packed & 0xFF);
}