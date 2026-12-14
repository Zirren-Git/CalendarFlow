import 'dart:io';

import 'package:flow/api/settings.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:window_manager/window_manager.dart';

import '../main.dart';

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

/// Identity of the scaffold [FlowNavigation] builds.
///
/// Held here, not per instance: a fresh key on every build tells Flutter the
/// scaffold is a different widget each time, which throws the scaffold and
/// everything under it away and remounts them from nothing. Any state a
/// rebuild is meant to keep is lost with it, most visibly the schedule tab's
/// scroll position, which jumped back to the top whenever the tab rebuilt.
final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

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
        PreferredSizeWidget appBar =
            WindowTitleBar<SettingsCubit, FlowSettings>(
              bottom: bottom,
              title: title == null ? null : Text(title!),
              actions: [
                ...actions,
                if (showEndDrawerButton)
                  IconButton(
                    tooltip: AppLocalizations.of(context).filter,
                    icon: const PhosphorIcon(PhosphorIconsLight.list),
                    onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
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
                  key: _scaffoldKey,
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
                  floatingActionButton: floatingActionButton,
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
    final location = GoRouterState.of(context).uri.path;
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
                                  height: 36,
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
