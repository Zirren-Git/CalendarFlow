/// The Web Mercator arithmetic a tile map is drawn with.
library;

import 'dart:math' as math;

/// Tile coordinates of a position at [zoom], kept fractional.
///
/// Web Mercator, which is what every tile server expects: the world projected
/// onto a square and split into a grid of `2^zoom` tiles per side. The results
/// stay fractional so a marker can be placed inside its own tile rather than
/// only on a tile boundary.
(double, double) tileFraction(double latitude, double longitude, int zoom) {
  final scale = math.pow(2, zoom).toDouble();
  final x = (longitude + 180) / 360 * scale;
  final latitudeRadians = latitude * math.pi / 180;
  final y =
      (1 -
          math.log(
            math.tan(latitudeRadians) + 1 / math.cos(latitudeRadians),
          ) /
              math.pi) /
      2 *
      scale;
  return (x, y);
}

/// Where a position sits inside a grid of [span] tiles centred on its own tile.
///
/// The answer is the fraction of the grid from its top-left, because that is
/// what a marker needs to be placed: an offset in pixels would change as the
/// grid is resized, and a fraction does not.
(double, double) _fractionInGrid(
  double latitude,
  double longitude,
  int zoom,
  int span,
) {
  final (x, y) = tileFraction(latitude, longitude, zoom);
  return (
    ((span - 1) ~/ 2 + (x - x.floor())) / span,
    ((span - 1) ~/ 2 + (y - y.floor())) / span,
  );
}

/// The alignment that puts a marker on [latitude], [longitude] in a grid of
/// [span] tiles at [zoom].
///
/// Flutter's [Alignment] runs from -1 at one edge to 1 at the other, so the
/// fraction of the grid becomes `2 * fraction - 1`.
({double x, double y}) markerAlignment(
  double latitude,
  double longitude,
  int zoom,
  int span,
) {
  final (fractionX, fractionY) = _fractionInGrid(
    latitude,
    longitude,
    zoom,
    span,
  );
  return (
    x: 2 * fractionX - 1,
    y: 2 * fractionY - 1,
  );
}

/// The tile the map's grid should start from, so the position is centred.
///
/// The position's own tile is the middle of an odd [span], which is what keeps
/// the marker near the middle of the view rather than in a corner.
(int, int) tileOrigin(
  double latitude,
  double longitude,
  int zoom,
  int span,
) {
  final (x, y) = tileFraction(latitude, longitude, zoom);
  final offset = (span - 1) ~/ 2;
  return (x.floor() - offset, y.floor() - offset);
}

/// The URL of one tile.
///
/// The subdomain cycles through the three the server publishes, which lets the
/// client fetch tiles in parallel rather than one at a time.
String tileUrl(int zoom, int x, int y) {
  final subdomain = ['a', 'b', 'c'][(x + y) % 3];
  return 'https://$subdomain.tile.openstreetmap.org/$zoom/$x/$y.png';
}