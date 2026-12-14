import 'dart:io';

import 'package:image/image.dart' as img;

/// Rasters the application logo from its vector source.
///
/// The launcher icon generator and the Linux icon generator both consume PNGs,
/// so the vector artwork has to be rasterised before either of them runs. It is
/// drawn here rather than with an SVG renderer because the mark is plain
/// geometry — three bars, three dots and two clock hands — and the app carries
/// no SVG dependency to render it with.
///
/// The output matches what the old artwork was: a 512x512 transparent PNG whose
/// only colour is the Flux cyan, so the icons built from it look the same on
/// every platform.
///
/// Rasterises [logo.svg] over `images/logo.png`. Called by the icon generator
/// before anything reads the PNG, and runnable on its own to refresh just the
/// logo.
Future<void> renderLogo() async {
  Directory.current = File.fromUri(Platform.script).parent.parent;
  const size = 512;
  final cyan = img.ColorRgb8(0x35, 0xcd, 0xef);

  final image = img.Image(width: size, height: size, numChannels: 4);

  // The vector is authored in a 32x32 box and scaled by `size / 32`, so the
  // same numbers read the same on any output size.
  double s(double value) => value * size / 32;
  int i(double value) => value.round();

  // The three bars. The vector authors them as `M6 <y> h<length>`, so each one
  // *starts* at x=6 rather than being centred there: getting this wrong shifts
  // every bar left, crops it off the canvas and buries the hour dots inside it,
  // which is what a logo with no visible dots and a clipped first bar means.
  for (final (y, length) in const <(double, double)>[
    (8, 11),
    (15.5, 15),
    (23, 8),
  ]) {
    img.drawLine(
      image,
      x1: i(s(6)),
      y1: i(s(y)),
      x2: i(s(6 + length)),
      y2: i(s(y)),
      color: cyan,
      thickness: i(s(2.25)),
    );
  }

  // The hour each bar starts at.
  for (final y in const <double>[8, 15.5, 23]) {
    img.fillCircle(
      image,
      x: i(s(4.25)),
      y: i(s(y)),
      radius: i(s(1.35)),
      color: cyan,
    );
  }

  // The clock hand sweeping over the day, pointing at the middle row.
  img.drawLine(
    image,
    x1: i(s(27)),
    y1: i(s(6.5)),
    x2: i(s(27)),
    y2: i(s(15)),
    color: cyan,
    thickness: i(s(2.25)),
  );
  img.drawLine(
    image,
    x1: i(s(27)),
    y1: i(s(15)),
    x2: i(s(22.5)),
    y2: i(s(15)),
    color: cyan,
    thickness: i(s(2.25)),
  );

  File('images/logo.png').writeAsBytesSync(img.encodePng(image));
}

Future<void> main() async => renderLogo();
