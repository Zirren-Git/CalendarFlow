import 'dart:math' as math;

import 'package:flow/models/map_tiles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tileFraction', () {
    test('the latitude and longitude origin is the middle of the grid', () {
      // Zero degrees is the centre of Mercator, so it lands on the middle of
      // the tile grid at every zoom rather than on a corner.
      for (var zoom = 0; zoom <= 10; zoom++) {
        final (x, y) = tileFraction(0, 0, zoom);
        final middle = math.pow(2, zoom) / 2;
        expect(x, closeTo(middle, 0.0001), reason: 'zoom $zoom');
        expect(y, closeTo(middle, 0.0001), reason: 'zoom $zoom');
      }
    });

    test('Gothenburg is in the northern half and slightly east', () {
      // Lindholmen, from the school's own restaurant list.
      final (x, y) = tileFraction(57.707371002858, 11.943660998691, 10);

      // East of Greenwich, so past the middle of the grid horizontally.
      expect(x, greaterThan(math.pow(2, 9)));
      // North of the equator, so above the middle of the grid vertically.
      expect(y, lessThan(math.pow(2, 9)));
      // And still inside the same tile column range.
      expect(x, greaterThan(0));
      expect(y, greaterThan(0));
    });

    test('further east always moves right', () {
      final (west, _) = tileFraction(57.7, 11.9, 10);
      final (east, _) = tileFraction(57.7, 11.99, 10);
      expect(east, greaterThan(west));
    });

    test('further north always moves up', () {
      final (_, south) = tileFraction(57.6, 11.94, 10);
      final (_, north) = tileFraction(57.8, 11.94, 10);
      // Up the screen means a smaller tile number, because the grid counts
      // from the top-left corner.
      expect(north, lessThan(south));
    });

    test('every zoom is a power-of-two refinement of the one below', () {
      const latitude = 57.707371002858;
      const longitude = 11.943660998691;
      final (x10, y10) = tileFraction(latitude, longitude, 10);
      final (x11, y11) = tileFraction(latitude, longitude, 11);
      expect(x11, closeTo(x10 * 2, 0.0001));
      expect(y11, closeTo(y10 * 2, 0.0001));
    });
  });

  group('tileOrigin', () {
    test('centres the position in an odd span', () {
      // A position exactly on a tile boundary has no fractional part, so the
      // origin is simply the tile before it.
      final (x, y) = tileOrigin(57.707371002858, 11.943660998691, 18, 3);
      final (fx, fy) = tileFraction(57.707371002858, 11.943660998691, 18);
      expect(x, fx.floor() - 1);
      expect(y, fy.floor() - 1);
    });

    test('the origin is a whole tile', () {
      final (x, y) = tileOrigin(57.7, 11.9, 18, 3);
      expect(x, isA<int>());
      expect(y, isA<int>());
    });
  });

  group('markerAlignment', () {
    test('a position in the middle tile lands inside the view', () {
      final alignment = markerAlignment(
        57.707371002858,
        11.943660998691,
        18,
        3,
      );

      // The alignment must be inside the view, or the marker is offscreen and
      // the map points at nothing.
      expect(alignment.x, inInclusiveRange(-1.0, 1.0));
      expect(alignment.y, inInclusiveRange(-1.0, 1.0));
    });

    test('a position at the very edge still lands inside the view', () {
      // Near the maximum latitude Mercator can express, which is the case that
      // breaks a naive projection.
      for (final latitude in <double>[-85.0, 0.0, 85.0]) {
        final alignment = markerAlignment(latitude, 0, 18, 3);
        expect(alignment.x, inInclusiveRange(-1.0, 1.0));
        expect(alignment.y, inInclusiveRange(-1.0, 1.0));
      }
    });

    test('the same position at every zoom lands inside the view', () {
      for (var zoom = 1; zoom <= 18; zoom++) {
        final alignment = markerAlignment(57.707, 11.9436, zoom, 3);
        expect(alignment.x, inInclusiveRange(-1.0, 1.0), reason: 'zoom $zoom');
        expect(alignment.y, inInclusiveRange(-1.0, 1.0), reason: 'zoom $zoom');
      }
    });
  });

  group('tileUrl', () {
    test('uses the expected tile server', () {
      expect(tileUrl(18, 144424, 86257), contains('tile.openstreetmap.org'));
      expect(tileUrl(18, 144424, 86257), contains('/18/144424/86257.png'));
    });

    test('cycles the three subdomains', () {
      final hosts = <String>{
        for (var x = 0; x < 9; x++) Uri.parse(tileUrl(1, x, 0)).host,
      };
      // All three, and no more.
      expect(hosts, hasLength(3));
      expect(hosts.every((host) => host.startsWith(RegExp(r'[abc]\.'))), isTrue);
    });
  });
}