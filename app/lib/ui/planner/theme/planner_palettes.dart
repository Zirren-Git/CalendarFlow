/// The curated design palettes of the app.
///
/// Every design is one record: a main colour and an accent colour, plus the
/// canvas and the card it paints in each brightness. A screen reads a
/// [PlannerColors] built here, so a design change repaints the whole app
/// through one source. This file is presentation only: no data model, storage
/// rule or synchronization rule reads it.
library;

import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';

import 'planner_theme.dart';

/// One design: its colours, the surfaces it paints in each brightness, and
/// the one brightness it paints in.
///
/// Every design has a fixed brightness: a design is the appearance control,
/// so there is no separate light/dark switch to resolve. The palette still
/// stores both colour sets, so a mode could be re-added later without
/// touching the colour data.
class PlannerPalette {
  const PlannerPalette({
    required this.id,
    required this.primary,
    required this.secondary,
    required this.canvasLight,
    required this.cardLight,
    required this.canvasDark,
    required this.cardDark,
    required this.brightness,
  });

  /// The name the settings store. Proper noun, never localised.
  final String id;

  /// The one brightness this design paints in, for every surface.
  final Brightness brightness;

  /// The main colour: buttons, the selection wash, the interactive marks.
  final Color primary;

  /// The second colour: chips and secondary marks beside the main one.
  final Color secondary;

  /// The canvas in the light design.
  final Color canvasLight;

  /// The card in the light design.
  final Color cardLight;

  /// The canvas in the dark design.
  final Color canvasDark;

  /// The card in the dark design.
  final Color cardDark;

  /// The tokens a screen reads in the light design.
  PlannerColors light() => plannerSurfaces(brightness: Brightness.light)
      .copyWith(
        accent: primary,
        canvas: canvasLight,
        card: cardLight,
      );

  /// The tokens a screen reads in the dark design.
  PlannerColors dark() => plannerSurfaces(brightness: Brightness.dark)
      .copyWith(
        accent: primary,
        canvas: canvasDark,
        card: cardDark,
      );

  /// The tokens a screen reads for this design, at its fixed brightness.
  /// This is the single resolution point: brightness is a property of the
  /// design, never of a caller or the platform.
  PlannerColors tokens() =>
      brightness == Brightness.dark ? dark() : light();

  /// The full colour scheme for one brightness, derived the same way every
  /// other design is, so containers and error colours stay usable.
  FlexSchemeColor scheme(Brightness brightness) => FlexSchemeColor.from(
    primary: primary,
    secondary: secondary,
    brightness: brightness,
  );
}

/// The seven curated designs, in the order the pickers show them: the four
/// light designs first, then the three dark ones.
const List<PlannerPalette> plannerPalettes = <PlannerPalette>[
  // Warm white: a warm paper canvas with terracotta ink.
  PlannerPalette(
    id: 'warmWhite',
    primary: Color(0xFFB4552D),
    secondary: Color(0xFF8A7A5C),
    canvasLight: Color(0xFFFAF5EE),
    cardLight: Color(0xFFFFFDF9),
    canvasDark: Color(0xFF1C1917),
    cardDark: Color(0xFF292420),
    brightness: Brightness.light,
  ),
  // Cool: a calm steel-blue canvas, the design the app grew up with.
  PlannerPalette(
    id: 'cool',
    primary: Color(0xFF3D6BA8),
    secondary: Color(0xFF5C8A5C),
    canvasLight: Color(0xFFF3F6FA),
    cardLight: Color(0xFFFFFFFF),
    canvasDark: Color(0xFF151A22),
    cardDark: Color(0xFF1F2733),
    brightness: Brightness.light,
  ),
  // Sakura: blossom pink on a soft blush canvas.
  PlannerPalette(
    id: 'sakura',
    primary: Color(0xFFD45A93),
    secondary: Color(0xFF9A7BB5),
    canvasLight: Color(0xFFFFF4F7),
    cardLight: Color(0xFFFFFFFF),
    canvasDark: Color(0xFF1F1319),
    cardDark: Color(0xFF2C1C24),
    brightness: Brightness.light,
  ),
  // Baby blue: a light sky canvas with a clear blue mark.
  PlannerPalette(
    id: 'babyBlue',
    primary: Color(0xFF3F8FCF),
    secondary: Color(0xFF57B8A5),
    canvasLight: Color(0xFFEFF7FE),
    cardLight: Color(0xFFFFFFFF),
    canvasDark: Color(0xFF101B26),
    cardDark: Color(0xFF182735),
    brightness: Brightness.light,
  ),
  // AMOLED: pure black in the dark design, the cleanest white in the light.
  PlannerPalette(
    id: 'amoled',
    primary: Color(0xFF3A82FF),
    secondary: Color(0xFF22C55E),
    canvasLight: Color(0xFFFFFFFF),
    cardLight: Color(0xFFF6F7F9),
    canvasDark: Color(0xFF000000),
    cardDark: Color(0xFF101010),
    brightness: Brightness.dark,
  ),
  // Graphite: the grey in-between, a slate canvas at rest.
  PlannerPalette(
    id: 'graphite',
    primary: Color(0xFF6E7B8B),
    secondary: Color(0xFF8FA3B8),
    canvasLight: Color(0xFFF1F2F4),
    cardLight: Color(0xFFFFFFFF),
    canvasDark: Color(0xFF1A1D21),
    cardDark: Color(0xFF24282E),
    brightness: Brightness.dark,
  ),
  // Midnight: the dark in-between, a deep navy that is not black.
  PlannerPalette(
    id: 'midnight',
    primary: Color(0xFF5C7CFA),
    secondary: Color(0xFF38BDF8),
    canvasLight: Color(0xFFF1F4FB),
    cardLight: Color(0xFFFFFFFF),
    canvasDark: Color(0xFF101528),
    cardDark: Color(0xFF1A2138),
    brightness: Brightness.dark,
  ),
];

/// The default id: the first light design, used when a stored name is gone.
const String plannerDefaultPaletteId = 'warmWhite';

/// The palette tokens for a stored design name, at that design's fixed
/// brightness. An unknown name resolves to the default palette.
PlannerColors plannerTokensFor(String id) =>
    plannerPaletteFor(id).tokens();

/// The palette a stored design name resolves to.
///
/// An unknown name, the empty "system" value and a name from a retired list
/// all resolve to the default, so a stored setting can never leave the app
/// colourless.
PlannerPalette plannerPaletteFor(String id) => plannerPalettes.firstWhere(
  (palette) => palette.id == id,
  orElse: () => plannerPalettes.firstWhere(
    (palette) => palette.id == plannerDefaultPaletteId,
  ),
);