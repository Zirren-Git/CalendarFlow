import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/brite/quick_add/brite_quick_add.dart';
import 'package:flow/ui/brite/shell/brite_destination.dart';
import 'package:flow/ui/brite/theme/brite_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import '../../../cubits/flow.dart';
import '../../../cubits/task.dart';
import 'package:go_router/go_router.dart';

import '../quick_add/brite_quick_add_writer.dart';
import '../theme/brite_labels.dart';

/// Width of the shell below which the rail becomes a bottom bar.
const double _briteShellBreakpoint = 720;
/// The navigation shell: a rail on a wide screen, a bottom bar on a narrow one.
///
/// The shell reads its destinations from [BriteDestinationRegistry] and never
/// lists a destination of its own, so a destination is added in one place.
///
/// The shell also offers the quick-create trigger, because the trigger is the
/// only part of the shell that is not a destination.
class BriteNavigationShell extends StatelessWidget {
  const BriteNavigationShell({
    super.key,
    required this.child,
    this.destinations = BriteDestinationRegistry.defaults,
    this.quickAddGroups = const [],
    this.quickAddPlaces = const [],
    this.quickAddPeople = const [],
    this.quickAddInitialKind = BriteQuickAddKind.task,
  });

  /// The screen the shell shows.
  final Widget child;

  /// The destinations the rail and the bottom bar show.
  ///
  /// Defaults to the registry order, which the customization dialog replaces
  /// with the user's own.
  final List<BriteDestination> destinations;

  /// The groups, Places and People the quick-add sheet offers.
  final List<BriteQuickAddOption> quickAddGroups;
  final List<BriteQuickAddOption> quickAddPlaces;
  final List<BriteQuickAddOption> quickAddPeople;

  /// The type the quick-add sheet opens on.
  final BriteQuickAddKind quickAddInitialKind;

  /// The path the router is showing, or an empty string when there is no
  /// router. The shell is also built by tests outside a router, so the lookup
  /// is optional and an empty path selects nothing.
  static String locationOf(BuildContext context) =>
      GoRouter.maybeOf(context)?.state.uri.path ?? '';

  @override
  Widget build(BuildContext context) {
    final destination = BriteDestinationRegistry.destinationFor(
      locationOf(context),
    );
    final quickAdd = _QuickAddButton(
      groups: quickAddGroups,
      places: quickAddPlaces,
      people: quickAddPeople,
      initialKind: quickAddInitialKind,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _briteShellBreakpoint) {
          // A NavigationBar asserts at least two destinations, and a rail with
          // fewer than that has nothing to choose between, so no bar is drawn.
          final showBar = destinations.length >= 2;
          return Scaffold(
            body: child,
            bottomNavigationBar: showBar
                ? _BriteBottomBar(
                    destinations: destinations,
                    selected: destination,
                  )
                : null,
            floatingActionButton: quickAdd,
          );
        }
        return Row(
          children: [
            _BriteRail(destinations: destinations, selected: destination),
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
class _BriteRail extends StatelessWidget {
  const _BriteRail({required this.destinations, required this.selected});

  final List<BriteDestination> destinations;
  final BriteDestination? selected;

  @override
  Widget build(BuildContext context) {
    final colors = briteColorsOf(context);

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
              const SizedBox(height: briteSpaceM),
              for (final destination in destinations)
                _BriteRailItem(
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
class _BriteRailItem extends StatelessWidget {
  const _BriteRailItem({required this.destination, required this.selected});

  final BriteDestination destination;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = briteColorsOf(context);
    final localizations = AppLocalizations.of(context);
    final label = destination.label(localizations);
    final accent = destination.accent ?? colors.accent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: briteSpaceS, vertical: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () => context.go(destination.path),
          borderRadius: BorderRadius.circular(briteChipRadius),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: briteSpaceS),
            decoration: BoxDecoration(
              color: selected ? briteWash(accent, alpha: 0.22) : null,
              borderRadius: BorderRadius.circular(briteChipRadius),
            ),
            child: Column(
              children: [
                Icon(
                  selected ? destination.filledIcon : destination.lightIcon,
                  size: 20,
                  color: selected ? accent : colors.textMuted,
                ),
                const SizedBox(height: briteSpaceXs),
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
    );
  }
}

/// The bottom bar on a narrow screen.
class _BriteBottomBar extends StatelessWidget {
  const _BriteBottomBar({required this.destinations, required this.selected});

  final List<BriteDestination> destinations;
  final BriteDestination? selected;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final current = selected;
    var selectedIndex = current == null ? 0 : destinations.indexOf(current);
    if (selectedIndex < 0) selectedIndex = 0;

    return NavigationBar(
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
    );
  }
}

/// The floating quick-create trigger.
class _QuickAddButton extends StatelessWidget {
  const _QuickAddButton({
    required this.groups,
    required this.places,
    required this.people,
    required this.initialKind,
  });

  final List<BriteQuickAddOption> groups;
  final List<BriteQuickAddOption> places;
  final List<BriteQuickAddOption> people;
  final BriteQuickAddKind initialKind;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);

    return FloatingActionButton(
      heroTag: 'brite-quick-add',
      tooltip: localizations.quickAdd,
      onPressed: () => _openSheet(context),
      child: const Icon(Icons.add),
    );
  }

  /// Opens the sheet, writes what it collects, and reports a failure.
  Future<void> _openSheet(BuildContext context) async {
    // The messenger and the writer are taken before the sheet opens, because a
    // BuildContext may not be used across an await that follows it.
    final messenger = ScaffoldMessenger.of(context);
    final localizations = AppLocalizations.of(context);
    final writer = BriteQuickAddWriter(
      flow: context.read<FlowCubit>(),
      tasks: context.read<TaskCubit>(),
    );
    final draft = await showBriteQuickAddSheet(
      context,
      groups: groups,
      places: places,
      people: people,
      initialKind: initialKind,
      labels: const BriteLabels(),
    );
    if (draft == null) return;
    final result = await writer.write(draft);
    if (result is BriteWriteFailed) {
      messenger.showSnackBar(
        SnackBar(content: Text(localizations.saveFailed)),
      );
    }
  }
}
