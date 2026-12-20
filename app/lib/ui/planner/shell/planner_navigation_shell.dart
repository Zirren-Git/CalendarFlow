import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/shell/planner_destination.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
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
        if (constraints.maxWidth < _plannerShellBreakpoint) {
          // A NavigationBar asserts at least two destinations, and a rail with
          // fewer than that has nothing to choose between, so no bar is drawn.
          final showBar = destinations.length >= 2;
          // No quick-create button of its own. Every routed page already
          // carries a create button, and the navigation those pages wrap
          // themselves in supplies one for the routes that do not. A second
          // button here drew two on top of each other, which is what the
          // Android screens showed.
          return Scaffold(
            body: child,
            bottomNavigationBar: showBar
                ? _PlannerBottomBar(
                    destinations: destinations,
                    selected: destination,
                  )
                : null,
          );
        }
        return Row(
          children: [
            _PlannerRail(destinations: destinations, selected: destination),
            Expanded(child: child),
          ],
        );
      },
    );
  }
}

/// The rail on a wide screen.
///
/// The rail holds only an icon and a label, so it keeps its width at 84 pixels
/// and never competes with the content beside it.
class _PlannerRail extends StatelessWidget {
  const _PlannerRail({required this.destinations, required this.selected});

  final List<PlannerDestination> destinations;
  final PlannerDestination? selected;

  @override
  Widget build(BuildContext context) {
    final colors = plannerColorsOf(context);

    // A Material, not a Container, because every entry below is an InkWell and
    // an InkWell needs a Material ancestor. A plain Container paints the same
    // colour and then throws when the first entry is tapped.
    return Material(
      color: colors.card,
      child: Container(
        width: 84,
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

    // The selection highlight is a fixed-size pill behind the content,
    // so the tab shape stays consistent regardless of text length.
    final isSelected = selected;
    final highlightColor = isSelected ? plannerWash(accent, alpha: 0.22) : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: plannerSpaceS, vertical: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () => context.go(destination.path),
          borderRadius: BorderRadius.circular(plannerChipRadius),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: plannerSpaceS),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(plannerChipRadius),
              border: Border.all(color: selected ? accent : colors.hairline),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Selection highlight that stays at full width
                if (isSelected)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      height: plannerSpaceXs * 2 + 20 + 4, // icon + spacing + text baseline
                      decoration: BoxDecoration(
                        color: highlightColor,
                        borderRadius: BorderRadius.circular(plannerChipRadius),
                      ),
                    ),
                  ),
                Column(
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom bar on a narrow screen.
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

    // The bar is a card, not a new surface, so it keeps the same colour as
    // every other module instead of staying light on the dark canvas. The
    // label is one ellipsised line, so six destinations stay readable rather
    // than wrapping a long word such as "Händelser" onto two lines.
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: colors.card,
        indicatorColor: plannerWash(colors.accent, alpha: 0.22),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(plannerChipRadius),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll(
          theme.textTheme.labelSmall?.copyWith(
            color: colors.textMuted,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => context.go(destinations[index].path),
        destinations: [
          for (final destination in destinations)
            NavigationDestination(
              icon: Icon(destination.lightIcon),
              selectedIcon: Icon(destination.filledIcon),
              label: destination.label(localizations),
            ),
        ],
      ),
    );
  }
}