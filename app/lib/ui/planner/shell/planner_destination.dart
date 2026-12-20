import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/planner_theme.dart';

/// One place the navigation shell can take the user.
///
/// The registry below is the only list a destination is named in. Adding a
/// destination is therefore one entry in that list, and no screen and no rail
/// needs a second change.
class PlannerDestination {
  const PlannerDestination({
    required this.id,
    required this.label,
    required this.lightIcon,
    required this.filledIcon,
    required this.path,
    required this.accent,
  });

  /// A stable identifier, persisted when the user reorders or hides a
  /// destination. The path would change under a renamed route, so the id is
  /// separate from it.
  final String id;

  /// The name the user reads, in the language they picked.
  ///
  /// Built from the app's existing localisation keys, so a new destination
  /// needs no new translation when a key already covers it.
  final String Function(AppLocalizations) label;

  final IconData lightIcon;
  final IconData filledIcon;

  /// The route the destination selects.
  final String path;

  /// The pastel the rail draws the destination in.
  ///
  /// Null uses the theme accent, which is what a destination that carries no
  /// category of its own should do.
  final Color? accent;

  @override
  bool operator ==(Object other) => other is PlannerDestination && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Every destination the application can route to.
///
/// The list holds only destinations whose route already exists, because a rail
/// entry that leads nowhere is worse than no entry. A destination added later
/// is one entry here, and then one line in [PlannerDestinationRegistry.defaults].
///
/// A screen and a route that exist but are not here are still reachable from
/// inside Settings. The registry is what the rail shows, not what the app can
/// do.
class PlannerDestinationRegistry {
  const PlannerDestinationRegistry._();

  /// The daily hub, where the app opens.
  static const home = PlannerDestination(
    id: 'home',
    label: _homeLabel,
    lightIcon: PhosphorIconsLight.squaresFour,
    filledIcon: PhosphorIconsFill.squaresFour,
    path: '/',
    accent: plannerLavender,
  );

  /// The calendar as a month or a week.
  static const calendar = PlannerDestination(
    id: 'calendar',
    label: _calendarLabel,
    lightIcon: PhosphorIconsLight.calendar,
    filledIcon: PhosphorIconsFill.calendar,
    path: '/calendar',
    accent: plannerSky,
  );

  /// The user's own events, which are the events a CalDAV source syncs.
  static const events = PlannerDestination(
    id: 'events',
    label: _eventsLabel,
    lightIcon: PhosphorIconsLight.calendarBlank,
    filledIcon: PhosphorIconsFill.calendarBlank,
    path: '/events',
    accent: plannerMint,
  );

  /// The school timetable imported from Skola24.
  static const schedule = PlannerDestination(
    id: 'schedule',
    label: _scheduleLabel,
    lightIcon: PhosphorIconsLight.graduationCap,
    filledIcon: PhosphorIconsFill.graduationCap,
    path: '/schedule',
    accent: plannerPeach,
  );

  /// The tests GTC publishes.
  static const tests = PlannerDestination(
    id: 'tests',
    label: _testsLabel,
    lightIcon: PhosphorIconsLight.calendarCheck,
    filledIcon: PhosphorIconsFill.calendarCheck,
    path: '/tests',
    accent: plannerRose,
  );

  /// The canteen menus for the two campuses.
  static const food = PlannerDestination(
    id: 'food',
    label: _foodLabel,
    lightIcon: PhosphorIconsLight.bowlFood,
    filledIcon: PhosphorIconsFill.bowlFood,
    path: '/food',
    accent: plannerSand,
  );

  /// The settings page, reachable from the rail and the customize dialog.
  static const settings = PlannerDestination(
    id: 'settings',
    label: _settingsLabel,
    lightIcon: PhosphorIconsLight.gear,
    filledIcon: PhosphorIconsFill.gear,
    path: '/settings',
    accent: plannerSand,
  );

  /// Every destination the rail can show.
  ///
  /// A destination that exists but is not in [defaults] is still in the app:
  /// it is offered by the customization dialog and otherwise lives under
  /// Settings.
  static const all = <PlannerDestination>[
    home,
    calendar,
    events,
    schedule,
    tests,
    food,
    settings,
  ];

  /// The destinations the rail shows before the user changes anything.
  ///
  /// The order is the order the rail draws them, and the hub reuses it for the
  /// bento grid.
  static const defaults = <PlannerDestination>[home, calendar, schedule, food];

  /// The destination a path selects, or null when no destination owns it.
  ///
  /// A path is matched exactly for the root and by prefix for the rest, so a
  /// detail route such as `/calendar/day` keeps its destination selected.
  static PlannerDestination? destinationFor(String path) {
    if (path.isEmpty) return null;
    final exact = all.where((item) => item.path == path);
    if (exact.isNotEmpty) return exact.first;
    final prefixed = all
        .where((item) => item.path != '/' && path.startsWith('${item.path}/'))
        .toList();
    if (prefixed.isEmpty) return null;
    // The longest prefix wins, so a nested route picks its own destination
    // rather than the shortest one that happens to match.
    prefixed.sort((left, right) => right.path.length.compareTo(left.path.length));
    return prefixed.first;
  }
}

String _homeLabel(AppLocalizations l) => l.dashboard;
String _calendarLabel(AppLocalizations l) => l.calendar;
String _eventsLabel(AppLocalizations l) => l.events;
String _scheduleLabel(AppLocalizations l) => l.schedule;
String _testsLabel(AppLocalizations l) => l.gtcTestsTitle;
String _foodLabel(AppLocalizations l) => l.foodTitle;

String _settingsLabel(AppLocalizations l) => l.settingsTitle;