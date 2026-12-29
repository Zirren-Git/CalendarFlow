import 'package:flow/helpers/color.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Alpha of the event colour used as the card's tint in dark mode.
///
/// Low enough that the charcoal card surface still reads through it: a card
/// should look like it belongs to the theme with a hint of its colour, not like
/// a block of paint. High enough that the colour is unmistakable at a glance.
const double _kCardTintAlpha = 0.18;

/// Alpha of the event colour used behind the category badge.
///
/// A little stronger than the card tint so the badge is a distinct object on
/// the card rather than part of the wash.
const double _kBadgeAlpha = 0.25;

/// Alpha of the paint used for the accent bar's outer glow.
///
/// The glow is what makes the bar read as lit rather than printed. Two passes
/// at a low alpha blur into the card; one pass at a high alpha would be a halo.
const double _kGlowAlpha = 0.22;

/// One event drawn the way dark mode wants it.
///
/// In a dark theme a saturated block glowing against a near-black surface
/// glares, and a flat line tells the user nothing about the event. So the card
/// carries the event's colour as a low-opacity tint, marks the event with a thin
/// bar at full brightness, and labels the type with a small circular badge. The
/// result is a card that keeps the event's identity without shouting it.
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.title,
    required this.color,
    required this.icon,
    this.subtitle,
    this.location,
    this.start,
    this.end,
    this.badgeLabel,
    this.onTap,
    this.trailing,
  });

  /// The event's name, shown in a lighter pastel of [color].
  final String title;

  /// The event's own colour, already resolved by the caller.
  final Color color;

  /// Icon standing for the event's category, drawn inside the badge.
  final IconData icon;

  /// A line under the title, usually a teacher or a description.
  final String? subtitle;

  /// Where the event happens, appended after [subtitle] when both exist.
  final String? location;

  /// Start of the event, shown on the right of the card.
  final DateTime? start;

  /// End of the event, shown after [start].
  final DateTime? end;

  /// Short text inside the badge, when the category has one worth showing.
  final String? badgeLabel;

  /// Opens the event's editor.
  final VoidCallback? onTap;

  /// Extra content placed at the far end of the row, for example a checkbox.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final accent = fitSurfaceColor(color, theme.brightness);
    final titleColor = pastelText(accent, theme.brightness);

    final timeLabel = start == null ? null : _formatRange(locale, start, end);

    final details = [
      if (subtitle != null && subtitle!.trim().isNotEmpty) subtitle!.trim(),
      if (location != null && location!.trim().isNotEmpty) location!.trim(),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: accent.withValues(alpha: _kCardTintAlpha),
        borderRadius: BorderRadius.circular(plannerCardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The accent bar, with a glow behind it.
                SizedBox(
                  width: 3,
                  height: 44,
                  child: Stack(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: _kGlowAlpha),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: const SizedBox.expand(),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // The category badge.
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: _kBadgeAlpha),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: badgeLabel != null
                        ? Text(
                            badgeLabel!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : PhosphorIcon(icon, size: 16, color: accent),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.isEmpty ? '—' : title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: titleColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          details,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (timeLabel != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    timeLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (trailing != null) ...[const SizedBox(width: 4), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// `08:15 - 10:00`, or just the start for an event with no end.
  ///
  /// An event that carries no end time of its own is a moment, and an event
  /// whose end falls on another day is shown with its start alone rather than
  /// with a time that does not belong to this day.
  String _formatRange(String locale, DateTime? start, DateTime? end) {
    if (start == null) return '';
    final startLabel = DateFormat.Hm(locale).format(start);
    if (end == null) return startLabel;
    if (end.difference(start).inDays != 0) return startLabel;
    return '$startLabel - ${DateFormat.Hm(locale).format(end)}';
  }
}

/// A lighter pastel of [color] for text on a dark card, or the colour itself
/// when it already reads as a pastel.
///
/// The card is tinted with 18% of the colour, so the surface behind the text is
/// the charcoal card rather than the colour. Text in the colour at full
/// brightness would read as a solid slab of it; lifting the lightness while
/// keeping the hue keeps the colour's identity and turns the text into a pastel
/// tone, which is what a dark theme wants. Saturation is trimmed as the
/// lightness rises, so the result stays a pastel instead of a fluorescent one.
Color pastelText(Color color, Brightness brightness) {
  if (brightness == Brightness.light) return color;
  final hsl = HSLColor.fromColor(color);
  final lifted = (hsl.lightness + 0.30).clamp(0.0, 0.92).toDouble();
  final softer = (hsl.saturation * 0.78).clamp(0.0, 0.75).toDouble();
  return HSLColor.fromAHSL(1.0, hsl.hue, softer, lifted).toColor();
}