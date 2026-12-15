import 'package:flow/models/school_location.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Where the user is for one day, read from the day's rooms.
///
/// The calendar and the timetable both ask the same question, so the answer is
/// drawn once here and the two views hand in their rooms in the order the day
/// happens.
class DayPlaceBanner extends StatelessWidget {
  const DayPlaceBanner({super.key, required this.rooms, this.compact = false});

  /// The day's rooms, in the order the lessons happen.
  final List<String?> rooms;

  /// Whether to draw only the campuses, without the sentence around them.
  ///
  /// Used where the banner sits inside a column that already has a heading.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final places = placesOfDay(rooms);

    final text = places.isEmpty
        ? localizations.noLessonsToPlace
        : places.length == 1
        ? localizations.whereYouAreToday(_placeName(context, places.first))
        : localizations.whereYouSwitchToday(
            _placeName(context, places.first),
            _placeName(context, places.last),
          );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PhosphorIcon(
            PhosphorIconsLight.mapPin,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _placeName(BuildContext context, SchoolLocation place) =>
      place == SchoolLocation.torslanda
      ? AppLocalizations.of(context).placeTorslanda
      : AppLocalizations.of(context).placeLindholmen;
}