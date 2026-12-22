import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'package:flow/src/generated/i18n/app_localizations.dart';

/// Presets offered before the fine controls, so the common case is one tap.
///
/// Chosen to be distinguishable from each other at a small size and to read on
/// both the light and the dark surfaces, which is why nothing near the middle
/// greys is here.
const kColorPickerPresets = <Color>[
  Color(0xFF35CDEF),
  Color(0xFF2196F3),
  Color(0xFF3F51B5),
  Color(0xFF9C27B0),
  Color(0xFFE91E63),
  Color(0xFFF44336),
  Color(0xFFFF5722),
  Color(0xFFFF9800),
  Color(0xFFFFC107),
  Color(0xFF8BC34A),
  Color(0xFF4CAF50),
  Color(0xFF009688),
  Color(0xFF795548),
  Color(0xFF607D8B),
];

/// Writes a colour as the `#RRGGBB` the settings store, upper-cased so a picked
/// colour and one typed by hand compare equal.
String colorToHex(Color color) {
  return '#${colorToHexDigits(color)}';
}

/// The six hex digits of a colour, without the leading `#`, for a field that
/// shows the `#` as its own prefix.
///
/// The channels are fractions in 0..1, so they are scaled back to 0..255 rather
/// than truncated: `0.207.toInt()` is 0, which reads as black for every colour.
String colorToHexDigits(Color color) {
  String two(double channel) => (channel * 255)
      .round()
      .clamp(0, 255)
      .toRadixString(16)
      .padLeft(2, '0')
      .toUpperCase();
  return '${two(color.r)}${two(color.g)}${two(color.b)}';
}

/// Asks for a single colour and returns it, or null when the dialog is dismissed.
///
/// A dialog rather than an inline row: the controls it needs (hue, saturation
/// and lightness, a hex field and the presets) do not fit the height of a
/// settings row, and a picker that has to be scrolled inside one is worse than
/// one that opens on its own.
Future<Color?> showColorPicker(
  BuildContext context, {
  required Color initial,
}) async {
  return showDialog<Color>(
    context: context,
    builder: (context) => ColorPickerDialog(initial: initial),
  );
}

class ColorPickerDialog extends StatefulWidget {
  final Color initial;

  const ColorPickerDialog({super.key, required this.initial});

  @override
  State<ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<ColorPickerDialog> {
  late HSLColor _hsl = HSLColor.fromColor(widget.initial);
  late final TextEditingController _hexController = TextEditingController(
    text: colorToHexDigits(widget.initial),
  );

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  Color get _color => _hsl.toColor();

  /// Applies a hue, saturation or lightness change and keeps the hex field in
  /// step, so the two can never disagree about what is picked.
  void _updateHSL({double? hue, double? saturation, double? lightness}) {
    setState(() {
      _hsl = HSLColor.fromAHSL(
        1,
        hue ?? _hsl.hue,
        saturation ?? _hsl.saturation,
        lightness ?? _hsl.lightness,
      );
      _hexController.text = colorToHexDigits(_color);
    });
  }

  /// Reads the hex field. An unparseable value is left as it is rather than
  /// reset, so someone halfway through typing `1` is not interrupted.
  void _applyHex() {
    final text = _hexController.text.trim().replaceFirst('#', '');
    if (text.length != 6) return;
    final value = int.tryParse(text, radix: 16);
    if (value == null) return;
    setState(() => _hsl = HSLColor.fromColor(Color(0xFF000000 | value)));
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(localization.pickColor),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The colour as it is now, so the sliders have something to
              // answer to while they are being dragged.
              Container(
                height: 64,
                decoration: BoxDecoration(
                  color: _color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _ColorWheel(
                hue: _hsl.hue,
                saturation: _hsl.saturation,
                lightness: _hsl.lightness,
                onChanged: (hue, saturation) =>
                    _updateHSL(hue: hue, saturation: saturation),
              ),
              _labelledSlider(
                label: localization.lightness,
                display: '${(_hsl.lightness * 100).round()}%',
                value: _hsl.lightness,
                max: 1,
                onChanged: (value) => _updateHSL(lightness: value),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _hexController,
                decoration: InputDecoration(
                  labelText: '#RRGGBB',
                  prefixText: '#',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: const PhosphorIcon(PhosphorIconsLight.check),
                    tooltip: localization.save,
                    onPressed: _applyHex,
                  ),
                ),
                onSubmitted: (_) => _applyHex(),
              ),
              const SizedBox(height: 16),
              Text(
                localization.presetColors,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in kColorPickerPresets)
                    _PresetSwatch(
                      color: preset,
                      selected: preset.toARGB32() == _color.toARGB32(),
                      onTap: () => setState(() {
                        _hsl = HSLColor.fromColor(preset);
                        _hexController.text = colorToHexDigits(preset);
                      }),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localization.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_color),
          child: Text(localization.save),
        ),
      ],
    );
  }

  Widget _labelledSlider({
    required String label,
    required String display,
    required double value,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(
              display,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(0.0, max),
          max: max,
          divisions: max <= 1 ? 100 : (max * 2).round(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _PresetSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _PresetSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).colorScheme.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}

/// The classic colour wheel: hue around the circle, saturation along the
/// radius, lightness on the slider under the wheel.
class _ColorWheel extends StatelessWidget {
  const _ColorWheel({
    required this.hue,
    required this.saturation,
    required this.lightness,
    required this.onChanged,
  });

  final double hue;
  final double saturation;
  final double lightness;
  final void Function(double hue, double saturation) onChanged;

  void _report(Offset local, double side) {
    final center = Offset(side / 2, side / 2);
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    final radius = side / 2;
    final sat = (math.sqrt(dx * dx + dy * dy) / radius).clamp(0.0, 1.0);
    var angle = math.atan2(dy, dx) * 180 / math.pi;
    if (angle < 0) angle += 360;
    onChanged(angle, sat);
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) => GestureDetector(
          onTapDown: (d) => _report(d.localPosition, constraints.maxWidth),
          onPanStart: (d) => _report(d.localPosition, constraints.maxWidth),
          onPanUpdate: (d) => _report(d.localPosition, constraints.maxWidth),
          child: CustomPaint(
            painter: _WheelPainter(
              hue: hue,
              saturation: saturation,
              lightness: lightness,
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws the hue ring, the saturation ramp and the mark of the picked spot.
class _WheelPainter extends CustomPainter {
  const _WheelPainter({
    required this.hue,
    required this.saturation,
    required this.lightness,
  });

  final double hue;
  final double saturation;
  final double lightness;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    // The wheel is drawn as polar segments: hue by angle, saturation by ring.
    // Gradients of this kind are not available on the forked paint stack, so
    // the rings are painted directly, which costs one paint call per segment.
    const rings = 8;
    const segments = 72;
    for (var ring = 0; ring < rings; ring++) {
      final inner = radius * ring / rings;
      final outer = radius * (ring + 1) / rings;
      final width = (outer - inner) + 1;
      final mid = (inner + outer) / 2;
      for (var seg = 0; seg < segments; seg++) {
        final angle = 360.0 * seg / segments;
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = HSLColor.fromAHSL(
            1,
            angle,
            ring / (rings - 1),
            lightness,
          ).toColor();
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: mid),
          angle * math.pi / 180 - 360.0 / segments * math.pi / 360,
          360.0 / segments * math.pi / 180 + 0.02,
          false,
          paint,
        );
      }
    }
    final angle = hue * math.pi / 180;
    final mark = center +
        Offset(math.cos(angle), math.sin(angle)) * (saturation * radius);
    canvas.drawCircle(
      mark,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
    canvas.drawCircle(
      mark,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black87,
    );
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.hue != hue ||
      old.saturation != saturation ||
      old.lightness != lightness;
}
