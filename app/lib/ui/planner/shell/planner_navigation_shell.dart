import 'dart:io';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/shell/planner_destination.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_press.dart';
import 'package:flow/ui/planner/widgets/planner_vibrancy.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Width of the shell below which the rail becomes a bottom bar.
const double _plannerShellBreakpoint = 720;

/// The navigation shell: a rail on a wide screen, a bottom bar on a narrow one.
///
/// The shell reads its destinations from [PlannerDestinationRegistry] and never
/// lists a destination of its own, so a destination is added in one place.
class PlannerNavigationShell extends StatelessWidget {
  const PlannerNavigationShell({
    super.key,
    required this.child,
    this.destinations = PlannerDestinationRegistry.defaults,
  });

  /// The screen the shell shows.
  final Widget child;

  /// The destinations the rail and the bottom bar show.
  ///
  /// Defaults to the registry order, which the customization dialog replaces
  /// with the user's own.
  final List<PlannerDestination> destinations;

  /// The path the router is showing, or an empty string when there is no
  /// router. The shell is also built by tests outside a router, so the lookup
  /// is optional and an empty path selects nothing.
  static String locationOf(BuildContext context) =>
      GoRouter.maybeOf(context)?.state.uri.path ?? '';

  @override
  Widget build(BuildContext context) {
    final destination = PlannerDestinationRegistry.destinationFor(
      locationOf(context),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _plannerShellBreakpoint ||
            Platform.isAndroid) {
          // A NavigationBar asserts at least two destinations, and a rail with
          // fewer than that has nothing to choose between, so no bar is drawn.
          final showBar = destinations.length >= 2;
          // No quick-create button of its own. Every routed page already
          // carries a create button, and the navigation those pages wrap
          // themselves in supplies one for the routes that do not. A second
          // button here drew two on top of each other, which is what the
          // Android screens showed.
          return Scaffold(
            backgroundColor: plannerColorsOf(context).canvas,
            body: child,
            bottomNavigationBar: showBar
                ? _PlannerBottomBar(
                    destinations: destinations,
                    selected: destination,
                  )
                : null,
          );
        }
        // The shell owns a canvas behind the routed page, so a fast tab
        // switch never exposes the bare window background between the rail
        // and the page. Without it the window shows through as a white flash.
        final colors = plannerColorsOf(context);
        return Scaffold(
          backgroundColor: colors.canvas,
          body: Row(
            children: [
              _PlannerRail(destinations: destinations, selected: destination),
              Expanded(child: child),
            ],
          ),
        );
      },
    );
  }
}

/// The rail on a wide screen.
///
/// The rail holds only an icon and a label, so it keeps its width at 120 pixels
/// and never competes with the content beside it. The rail is a frosted
/// surface, so the canvas reads through the blur behind it.
class _PlannerRail extends StatelessWidget {
  const _PlannerRail({required this.destinations, required this.selected});

  final List<PlannerDestination> destinations;
  final PlannerDestination? selected;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    // A Material, not a Container, because every entry below is an InkWell and
    // an InkWell needs a Material ancestor. The frosted surface paints the
    // colour, so the Material itself stays transparent.
    return PlannerVibrancy(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: 120,
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: colors.hairline)),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: plannerSpaceM),
                for (final destination in destinations)
                  _PlannerRailItem(
                    destination: destination,
                    selected: destination == selected,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One entry of the rail.
class _PlannerRailItem extends StatelessWidget {
  const _PlannerRailItem({required this.destination, required this.selected});

  final PlannerDestination destination;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);
    final localizations = AppLocalizations.of(context);
    final label = destination.label(localizations);
    final accent = destination.accent ?? colors.accent;

    // Every item keeps one fixed box, and the selection is a wash inside it,
    // so all tabs stay the same size whatever the label says and whatever
    // state the tab is in. The press wrapper scales the item while a finger
    // holds it, which is the touch feedback the iOS pass settled on.
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: plannerSpaceS,
        vertical: 2,
      ),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: PlannerPress(
          child: InkWell(
            onTap: () => context.go(destination.path),
            borderRadius: BorderRadius.circular(plannerChipRadius),
            child: Container(
              height: 72,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: plannerSpaceS),
              decoration: BoxDecoration(
                color: selected ? plannerWash(accent, alpha: 0.22) : null,
                borderRadius: BorderRadius.circular(plannerChipRadius),
                border: Border.all(color: selected ? accent : colors.hairline),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected ? destination.filledIcon : destination.lightIcon,
                    size: 20,
                    color: selected ? accent : colors.textMuted,
                  ),
                  const SizedBox(height: plannerSpaceXs),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selected ? colors.text : colors.textMuted,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom bar on a narrow screen.
///
/// The bar is an iOS-style tab bar: a frosted surface, an accent-wash pill
/// behind the selected destination, one ellipsised label line per tab, and a
/// press scale with a selection tick on every icon. The [NavigationBar] keeps
/// the semantics, the safe-area height and the animated selection, so the
/// restyle is a theme plus a frosted layer, not a hand-built bar.
class _PlannerBottomBar extends StatelessWidget {
  const _PlannerBottomBar({required this.destinations, required this.selected});

  final List<PlannerDestination> destinations;
  final PlannerDestination? selected;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final colors = plannerColorsOf(context);
    final theme = Theme.of(context);
    final current = selected;
    var selectedIndex = current == null ? 0 : destinations.indexOf(current);
    if (selectedIndex < 0) selectedIndex = 0;

    // The bar is a floating pill: the frosted surface is clipped to a pill,
    // it casts a soft shadow, and it floats inside the bottom margin instead
    // of touching the screen edge. The indicator is the accent wash in the
    // same pill shape, which is the selection shape the iOS pass settled on.
    final pillRadius = BorderRadius.circular(plannerPillRadius);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        plannerSpaceM,
        0,
        plannerSpaceM,
        plannerSpaceM,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: pillRadius,
          boxShadow: plannerShadows(colors.shadow),
        ),
        child: ClipRRect(
          borderRadius: pillRadius,
          child: Builder(
            builder: (context) => _bar(context, localizations, colors, theme, selectedIndex),
          ),
        ),
      ),
    );
  }

  Widget _bar(
    BuildContext context,
    AppLocalizations localizations,
    PlannerColors colors,
    ThemeData theme,
    int selectedIndex,
  ) {
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        indicatorColor: plannerWash(colors.accent, alpha: 0.22),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(plannerPillRadius),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll(
          theme.textTheme.labelSmall?.copyWith(
            color: colors.textMuted,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.accent
                : colors.textMuted,
          ),
        ),
      ),
      child: PlannerVibrancy(
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (index) => context.go(destinations[index].path),
          destinations: [
            for (final destination in destinations)
              NavigationDestination(
                icon: _PressIcon(icon: Icon(destination.lightIcon)),
                selectedIcon: _PressIcon(
                  icon: Icon(destination.filledIcon),
                ),
                label: destination.label(localizations),
              ),
          ],
        ),
      ),
    );
  }
}

/// A navigation icon that scales while a finger holds it.
///
/// The [NavigationBar] destination target is built by the bar itself, so the
/// press lands on the icon inside the destination. The selection tick fires
/// because a destination tap changes the selected value, the same rule the
/// rest of the app follows.
class _PressIcon extends StatelessWidget {
  const _PressIcon({required this.icon});

  final Icon icon;

  @override
  Widget build(BuildContext context) =>
      PlannerPress(haptic: true, child: icon);
}