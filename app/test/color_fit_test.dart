import 'dart:math' as math;

import 'package:flow/helpers/color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The colours a Swedish school's timetable viewer publishes for its subjects.
///
/// They are authored for a pale background, where a fully saturated block still
/// reads as that subject. These are the values that read as neon on this app's
/// obsidian dark surface until they are fitted.
final _schoolColors = <String, Color>{
  'Fully saturated red': const Color(0xFFFF0000),
  'Fully saturated green': const Color(0xFF00FF00),
  'Fully saturated blue': const Color(0xFF0000FF),
  'Fully saturated yellow': const Color(0xFFFFFF00),
  'Magenta': const Color(0xFFFF00FF),
  'Cyan': const Color(0xFF00FFFF),
  'Matematik teal': const Color(0xFF35CDEF),
  'A muted navy': const Color(0xFF2C4A7C),
  'A soft pink': const Color(0xFFF2A6C0),
  'A plain grey': const Color(0xFF808080),
};

void main() {
  group('a school colour fitted for the dark surface', () {
    test('keeps its hue, which is the subject identity', () {
      for (final entry in _schoolColors.entries) {
        final source = HSLColor.fromColor(entry.value);
        if (source.saturation < 0.0001) continue;
        final fitted = HSLColor.fromColor(
          fitSurfaceColor(entry.value, Brightness.dark),
        );
        expect(
          fitted.hue,
          closeTo(source.hue, 1.0),
          reason: '${entry.key} lost its hue: it is no longer that subject',
        );
      }
    });

    test('loses the fluorescence that read as neon', () {
      for (final entry in _schoolColors.entries) {
        // A grey keeps a zero chroma by design, so the band does not apply.
        if (HSLColor.fromColor(entry.value).saturation < 0.0001) continue;
        final fitted = fitSurfaceColor(entry.value, Brightness.dark);
        final hsl = HSLColor.fromColor(fitted);
        // The band is 0.58; the assertion leaves room for the drift of a
        // round-trip through the eight-bit colour a `Color` holds.
        expect(hsl.saturation, lessThanOrEqualTo(0.60), reason: entry.key);
        expect(hsl.saturation, greaterThanOrEqualTo(0.35), reason: entry.key);
      }
    });

    test('lands the whole palette on one perceived brightness', () {
      // The point of the fit. A palette the school authored at wildly varying
      // levels reads as one set on this surface, because perceived brightness
      // is what the eye compares, and every hue is moved to the same value.
      final luminances = _schoolColors.values
          .where((color) => HSLColor.fromColor(color).saturation > 0.0001)
          .map((color) => relativeLuminance(
              fitSurfaceColor(color, Brightness.dark),
            ))
          .toList();
      final lowest = luminances.reduce(math.min);
      final highest = luminances.reduce(math.max);
      expect(highest - lowest, lessThan(0.02),
          reason: 'the palette spread too wide to read as one set');
    });

    test('yellow is not left brighter than blue', () {
      // HSL lightness would leave the bright half of the circle standing out,
      // because yellow reads far brighter than blue at the same HSL value.
      final yellow = fitSurfaceColor(const Color(0xFFFFFF00), Brightness.dark);
      final blue = fitSurfaceColor(const Color(0xFF0000FF), Brightness.dark);
      expect(
        relativeLuminance(yellow), closeTo(relativeLuminance(blue), 0.02),
        reason: 'yellow still stands out against the darker half of the circle',
      );
    });

    test('a grey keeps no hue to protect', () {
      final fitted = fitSurfaceColor(const Color(0xFF808080), Brightness.dark);
      expect(HSLColor.fromColor(fitted).saturation, lessThan(0.0001));
      expect(relativeLuminance(fitted), greaterThan(0.05));
    });
  });

  group('a foreground chosen for a background', () {
    test('picks dark text for a pale block and light for a dark one', () {
      // The contract: whichever of the two carries more contrast, because that
      // is what "readable" means and neither a theme token nor a luminance
      // threshold gets it right.
      expect(relativeLuminance(onColorFor(const Color(0xFFFFFF00))), lessThan(0.5));
      expect(relativeLuminance(onColorFor(const Color(0xFFFFFFFF))), lessThan(0.5));
      expect(relativeLuminance(onColorFor(const Color(0xFF000080))), greaterThan(0.5));
      expect(relativeLuminance(onColorFor(const Color(0xFF0A0A0C))), greaterThan(0.5));
    });

    test('the bug it fixes: a raw pale block drew light text on light', () {
      // The theme token `onSecondaryContainer` is light in the dark theme, so a
      // pale school block carried light text on itself. The code did that by
      // asking the theme rather than the block.
      for (final hex in const ['FFFFFF00', 'FFF2A6C0', 'FF35CDEF', 'FFFFFFFF']) {
        final raw = Color(int.parse(hex, radix: 16));
        expect(
          contrastRatio(raw, const Color(0xFFFFFFFF)),
          lessThan(2),
          reason: 'white on the raw $hex is readable, so there was no bug',
        );
      }
    });

    test('the foreground always clears the WCAG AA threshold', () {
      for (final entry in _schoolColors.entries) {
        for (final brightness in Brightness.values) {
          final background = fitSurfaceColor(entry.value, brightness);
          expect(
            contrastRatio(background, onColorFor(background)),
            greaterThan(4.5),
            reason: '${entry.key} on $brightness does not reach 4.5:1',
          );
        }
      }
    });

    test('the fitted colours stay visible against the obsidian base', () {
      // Fitting them down for the dark surface must not make them vanish into
      // it, so the block still carries its own edge.
      final base = relativeLuminance(const Color(0xFF0A0A0C));
      for (final entry in _schoolColors.entries) {
        final fitted = relativeLuminance(
          fitSurfaceColor(entry.value, Brightness.dark),
        );
        expect(fitted, greaterThan(base * 3), reason: entry.key);
      }
    });
  });

  group('the same colours on the light surface', () {
    test('are pale enough for dark text', () {
      for (final entry in _schoolColors.entries) {
        final background = fitSurfaceColor(entry.value, Brightness.light);
        // A pale block reads as a tint on a white page, and dark text on it is
        // what keeps the label readable.
        expect(
          relativeLuminance(background),
          greaterThan(0.4),
          reason: entry.key,
        );
        expect(
          contrastRatio(background, onColorFor(background)),
          greaterThan(4.5),
          reason: entry.key,
        );
        expect(
          relativeLuminance(background),
          greaterThan(relativeLuminance(const Color(0xFF0A0A0C))),
          reason: '${entry.key} disappeared into the dark surface',
        );
      }
    });
  });
}