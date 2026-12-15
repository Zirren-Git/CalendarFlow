import 'package:flow/helpers/event.dart';
import 'package:flutter/material.dart';
import 'package:flow_api/models/event/item/model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveColor', () {
    test('a colour the user picked wins over the category colour', () {
      final item = FixedCalendarItem(
        name: 'Maths',
        category: CalendarItemCategory.lesson,
        color: '#2196F3',
        start: DateTime(2026, 9, 3),
        end: DateTime(2026, 9, 3, 1),
      );

      final resolved = item.resolveColor(
        lessonColor: const Color(0xFFF44336),
        examColor: const Color(0xFF4CAF50),
      );

      // The picked colour, not the lesson colour the settings offer.
      expect(resolved, const Color(0xFF2196F3));
    });

    test('without a picked colour the category colour is used', () {
      final item = FixedCalendarItem(
        name: 'Maths',
        category: CalendarItemCategory.lesson,
        start: DateTime(2026, 9, 3),
        end: DateTime(2026, 9, 3, 1),
      );

      final resolved = item.resolveColor(lessonColor: const Color(0xFFF44336));

      expect(resolved, const Color(0xFFF44336));
    });

    test('an unparseable colour falls back rather than crashing', () {
      final item = FixedCalendarItem(
        name: 'Maths',
        category: CalendarItemCategory.lesson,
        // Not a six-digit hex colour, so it cannot be a colour at all.
        color: 'blue',
        start: DateTime(2026, 9, 3),
        end: DateTime(2026, 9, 3, 1),
      );

      final resolved = item.resolveColor(lessonColor: const Color(0xFFF44336));

      expect(resolved, const Color(0xFFF44336));
    });

    test('keeping one colour per category outweighs the picked colour', () {
      final item = FixedCalendarItem(
        name: 'Maths',
        category: CalendarItemCategory.lesson,
        color: '#2196F3',
        start: DateTime(2026, 9, 3),
        end: DateTime(2026, 9, 3, 1),
      );

      final resolved = item.resolveColor(
        lessonColor: const Color(0xFFF44336),
        useScheduleColors: false,
      );

      // The user asked for one colour per category, so their pick stands aside.
      expect(resolved, const Color(0xFFF44336));
    });

    test('every picker swatch is a colour the resolver can read back', () {
      // The picker offers a fixed palette. Each entry has to survive the round
      // trip through the stored string, or picking it shows the category colour
      // instead of what the user chose.
      const palette = <String>[
        '#F44336',
        '#E91E63',
        '#9C27B0',
        '#673AB7',
        '#3F51B5',
        '#2196F3',
        '#03A9F4',
        '#00BCD4',
        '#009688',
        '#4CAF50',
        '#8BC34A',
        '#CDDC39',
        '#FFEB3B',
        '#FFC107',
        '#FF9800',
        '#FF5722',
        '#795548',
        '#9E9E9E',
        '#607D8B',
        '#000000',
      ];

      for (final hex in palette) {
        final resolved = parseCalendarItemColor(hex);
        expect(resolved, isNotNull, reason: hex);
        expect(resolved, isA<Color>(), reason: hex);
      }
    });
  });
}
