import 'dart:io';

import 'package:flow/api/settings.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/theme.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:window_manager/window_manager.dart';

import '../main.dart';
import 'quick_add.dart';

typedef _NavigationItem = ({
  String title,
  IconGetter icon,
  String link,
  VoidCallback? onTap,
});

List<_NavigationItem?> _getNavigationItems(BuildContext context) => [
  (
    title: AppLocalizations.of(context).dashboard,
    icon: IconGetter(
      PhosphorIconsLight.squaresFour,
      PhosphorIconsFill.squaresFour,
    ),
    link: "/",
    onTap: null,
  ),
  (
    title: AppLocalizations.of(context).calendar,
    icon: IconGetter(PhosphorIconsLight.calendar, PhosphorIconsFill.calendar),
    link: "/calendar",
    onTap: null,
  ),
  null,
  (
    title: AppLocalizations.of(context).events,
    icon: IconGetter(
      PhosphorIconsLight.calendarBlank,
      PhosphorIconsFill.calendarBlank,
    ),
    link: "/events",
    onTap: null,
  ),
  (
    title: AppLocalizations.of(context).schedule,
    icon: IconGetter(
      PhosphorIconsLight.graduationCap,
      PhosphorIconsFill.graduationCap,
    ),
    link: "/schedule",
    onTap: null,
  ),
  // The food screen is a destination of its own, not a sub-page of the
  // calendar: the two campuses publish on separate sites, and a tab per
  // campus is the only way to reach the one the user is at. The route exists
  // at /food; without an entry here it was reachable only by typing the
  // address, which is why the parsed menus never appeared.
  (
    title: AppLocalizations.of(context).foodTitle,
    icon: IconGetter(
      PhosphorIconsLight.bowlFood,
      PhosphorIconsFill.bowlFood,
    ),
    link: "/food",
    onTap: null,
  ),
  // The tests get a tab of their own only when the user asked for one; without
  // the setting they live inside the calendar alone.
  if (context.watch<SettingsCubit>().state.gtcTestsTab)
    (
      title: AppLocalizations.of(context).gtcTestsTitle,
      icon: IconGetter(
        PhosphorIconsLight.calendarCheck,
        PhosphorIconsFill.calendarCheck,
      ),
      link: "/tests",
      onTap: null,
    ),
];

// The sources page itself, its route and its service are all still here and
// still reachable at /sources; only the navigation entry was dropped, because
// the source list is set up once and then left alone.
List<_NavigationItem?> _getSecondaryItems(BuildContext context) => [
  null,
  (
    title: AppLocalizations.of(context).settings,
    icon: IconGetter(PhosphorIconsLight.gear, PhosphorIconsFill.gear),
    link: "/settings",
    onTap: () => openSettings(context),
  ),
];

const _drawerWidth = 280.0;
const _navigationBreakpoint = 840.0;

class FlowRootNavigation extends StatelessWidget {
  final Widget child;
  const FlowRootNavigation({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Material(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < _navigationBreakpoint;
          final reduceMotion = MediaQuery.disableAnimationsOf(context);
          return Row(
            textDirection: TextDirection.rtl,
            children: [
              Expanded(child: child),
              AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                width: isMobile ? 0 : _drawerWidth,
                curve: Curves.easeInOut,
                child: const ClipRect(
                  child: OverflowBox(
                    maxWidth: _drawerWidth,
                    minWidth: _drawerWidth,
                    alignment: Alignment.centerRight,
                    child: _FlowDrawer(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NativeWindowArea extends StatelessWidget {
  final Widget child;

  const _NativeWindowArea({required this.child});

  @override
  Widget build(BuildContext context) {
    return DragToMoveArea(
      child: GestureDetector(
        onSecondaryTap: () => windowManager.popUpWindowMenu(),
        child: child,
      ),
    );
  }
}

/// A scaffold identity for one route, so a route keeps its own scaffold.
///
/// A module-level [GlobalKey] used to be held here. One GlobalKey can belong
/// to only one Scaffold at a time, and a route transition briefly has two in
/// the tree, which the framework rejects as a duplicate key and which the user
/// saw as a flash on the first switch. Deriving the key from the route keeps
/// what the key was for (a rebuilt route starts from a fresh scaffold) without
/// a key that outlives the widget that owns it.
Key _scaffoldKeyFor(String location) =>
    ValueKey<String>('flow-scaffold-$location');

/// Identity of the scaffold [FlowNavigation] builds.
///
/// The route names it, so a rebuilt route starts from a fresh scaffold and a
/// transition never puts two scaffolds under one key.

class FlowNavigation extends StatelessWidget {
  final String? title;
  final Widget body;
  final PreferredSizeWidget? bottom;
  final Widget? endDrawer;
  final List<Widget> actions;
  final FloatingActionButton? floatingActionButton;

  const FlowNavigation({
    super.key,
    required this.title,
    required this.body,
    this.bottom,
    this.endDrawer,
    this.actions = const [],
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < _navigationBreakpoint;
        final showEndDrawerButton = isMobile && endDrawer != null;
        const drawer = _FlowDrawer();
        // The page title is large, bold and tightly tracked, the way the
        // iOS design pass set it. The tokens are read through the planner
        // library so one constant drives every page title in the app.
        final titleStyle = TextStyle(
          fontSize: plannerTitleSize,
          fontWeight: FontWeight.w700,
          letterSpacing: -plannerTitleSize * 0.022,
          color: plannerColorsOf(context).text,
        );
        PreferredSizeWidget appBar =
            WindowTitleBar<SettingsCubit, FlowSettings>(
              bottom: bottom,
              title: title == null ? null : Text(title!, style: titleStyle),
              actions: [
                ...actions,
                if (showEndDrawerButton)
                  IconButton(
                    tooltip: AppLocalizations.of(context).filter,
                    icon: const PhosphorIcon(PhosphorIconsLight.list),
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                  ),
              ],
            );

        if (!kIsWeb &&
            (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
          final child = appBar;
          appBar = PreferredSize(
            preferredSize: appBar.preferredSize,
            child: BlocBuilder<SettingsCubit, FlowSettings>(
              buildWhen: (previous, current) =>
                  previous.nativeTitleBar != current.nativeTitleBar,
              builder: (context, state) => state.nativeTitleBar
                  ? child
                  : _NativeWindowArea(child: child),
            ),
          );
        }

        return GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Row(
            textDirection: TextDirection.rtl,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Scaffold(
                  appBar: title == null ? null : appBar,
                  key: _scaffoldKeyFor(_currentLocation(context)),
                  bottomNavigationBar: (isMobile && !usePlannerShell)
                      ? _BottomNavigationBar(location: _currentLocation(context))
                      : null,
                  drawer: isMobile
                      ? const SafeArea(
                          child: Drawer(width: _drawerWidth, child: drawer),
                        )
                      : null,
                  endDrawer: isMobile && endDrawer != null
                      ? SafeArea(child: Drawer(child: endDrawer))
                      : null,
                  body: Row(
                    children: [
                      Expanded(child: body),
                      if (!isMobile && endDrawer != null)
                        SizedBox(width: 275, child: endDrawer!),
                    ],
                  ),
                  floatingActionButton:
                      floatingActionButton ??
                      (isMobile &&
                              _showsQuickAddFab(_currentLocation(context))
                          ? FloatingActionButton(
                              heroTag: 'quick-add',
                              onPressed: () => showQuickAddSheet(context),
                              tooltip: AppLocalizations.of(context).quickAdd,
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.onPrimary,
                              child: const PhosphorIcon(PhosphorIconsLight.plus),
                            )
                          : null),
                ),
              ),
            ].reversed.toList(),
          ),
        );
      },
    );
  }
}

class _FlowDrawer extends StatelessWidget {
  const _FlowDrawer();

  Widget _getItem(
    BuildContext context,
    String location,
    _NavigationItem? item,
  ) {
    var currentSelected = false;
    final link = item?.link;
    if (link == "/") {
      currentSelected = location == link;
    } else if (link != null) {
      currentSelected = location.startsWith(link);
    }
    return item == null
        ? const Divider(indent: 16, endIndent: 16)
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: ListTile(
              style: ListTileStyle.drawer,
              title: Text(
                item.title,
                style: TextStyle(
                  fontWeight: currentSelected
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),
              leading: Icon(currentSelected ? item.icon.fill : item.icon.light),
              onTap: item.onTap ?? () => GoRouter.of(context).go(item.link),
              selected: currentSelected,
              selectedColor: Theme.of(context).colorScheme.onPrimaryContainer,
              selectedTileColor: currentSelected
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
              shape: const BeveledRectangleBorder(
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
              ),
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final location = _currentLocation(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surfaceContainerLow,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SafeArea(
            child: DecoratedBox(
              // A gradient behind the whole drawer is the largest surface that
              // reads as deliberate rather than decorative, and it costs
              // nothing here because the drawer already has a container.
              decoration: BoxDecoration(
                gradient: Theme.of(context).extension<FlowGradients>()?.primary,
                border: Border(
                  right: BorderSide(
                    color: colorScheme.outlineVariant.withAlpha(120),
                  ),
                ),
              ),
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BlocBuilder<SettingsCubit, FlowSettings>(
                        builder: (context, state) {
                          final widget = AppBar(
                            backgroundColor: Colors.transparent,
                            leading: Padding(
                              padding: const EdgeInsets.all(8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.asset(
                                  isNightly
                                      ? "images/nightly.png"
                                      : "images/logo.png",
                                  width: 36,
                                ),
                              ),
                            ),
                            leadingWidth: 52,
                            title: const Text(
                              applicationName,
                              textAlign: TextAlign.center,
                            ),
                            centerTitle: true,
                            automaticallyImplyLeading: false,
                            titleTextStyle: Theme.of(context)
                                .textTheme
                                .titleMedium,
                          );
                          if (!kIsWeb &&
                              (Platform.isWindows ||
                                  Platform.isLinux ||
                                  Platform.isMacOS) &&
                              !state.nativeTitleBar) {
                            return _NativeWindowArea(child: widget);
                          }
                          return widget;
                        },
                      ),
                      Column(
                        children: _getNavigationItems(context)
                            .map((e) => _getItem(context, location, e))
                            .toList(),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: _getSecondaryItems(context)
                            .map((e) => _getItem(context, location, e))
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Bottom navigation for compact screens: the primary destinations as a
/// dark bar with a soft pill indicator, replacing the drawer as the way
/// around on phones. Wider screens keep the side drawer.
class _BottomNavigationBar extends StatelessWidget {
  const _BottomNavigationBar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final items = _getNavigationItems(
      context,
    ).whereType<_NavigationItem>().toList();
    var selected = 0;
    for (var i = 0; i < items.length; i++) {
      final link = items[i].link;
      final matches = link == '/' ? location == '/' : location.startsWith(link);
      if (matches) {
        selected = i;
        break;
      }
    }
    final theme = Theme.of(context);
    return NavigationBar(
      selectedIndex: selected,
      // Sixty-three, and not the eighty Material 3 defaults to: the schedule
      // grid holds fixed rows plus a line of text under it, and those need
      // every pixel of body a tall window has to spare. A taller bar overflows
      // the grid, so the height is what the grid needs rather than what looks
      // tallest.
      height: 63,
      onDestinationSelected: (index) => context.go(items[index].link),
      backgroundColor: theme.navigationBarTheme.backgroundColor,
      indicatorColor: theme.navigationBarTheme.indicatorColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      destinations: [
        for (final item in items)
          NavigationDestination(
            icon: Icon(item.icon.light),
            selectedIcon: Icon(item.icon.fill),
            label: item.title,
          ),
      ],
    );
  }
}

/// The path the app is showing, or an empty string when there is no router.
///
/// The shell is also built outside a router: by tests, and by pages that embed
/// it in a MaterialApp of their own. Asking for the router state without
/// checking took the whole screen down with a GoError in those cases, so the
/// lookup is optional. Callers treat an empty path as nothing being selected,
/// which is the right answer when there is no router to say otherwise.
String _currentLocation(BuildContext context) =>
    GoRouter.maybeOf(context)?.state.uri.path ?? '';
/// Pages that ship their own floating action button would otherwise share the
/// screen with the quick-add one, so the quick-add hides there.
bool _showsQuickAddFab(String path) {
  const ownButtonPrefixes = [
    '/calendar',
    '/events',
    '/notes',
    '/tasks',
    '/resources',
    '/sources',
    '/alarm',
  ];
  return !ownButtonPrefixes.any(
    (prefix) => path == prefix || path.startsWith('$prefix/'),
  );
}