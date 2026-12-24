import 'package:flow/ui/planner/shell/planner_destination.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/shell/planner_navigation_shell.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

void main() {
  group('PlannerDestinationRegistry', () {
    test('every listed destination exists in the app', () {
      expect(
        PlannerDestinationRegistry.all.map((item) => item.path),
        containsAll(<String>['/', '/calendar', '/schedule', '/food']),
      );
    });

    test('the defaults are a subset of all destinations', () {
      for (final destination in PlannerDestinationRegistry.defaults) {
        expect(
          PlannerDestinationRegistry.all,
          contains(destination),
          reason: '${destination.id} is not in the registry',
        );
      }
    });

    test('a destination is identified by its id', () {
      final home = PlannerDestinationRegistry.home;
      expect(home == PlannerDestinationRegistry.home, isTrue);
      expect(home == PlannerDestinationRegistry.calendar, isFalse);
      expect(home.hashCode, PlannerDestinationRegistry.home.hashCode);
    });

    test('an empty path selects nothing', () {
      expect(PlannerDestinationRegistry.destinationFor(''), isNull);
    });

    test('an unknown path selects nothing', () {
      expect(PlannerDestinationRegistry.destinationFor('/nonexistent'), isNull);
    });

    test('the root path selects the home destination', () {
      expect(
        PlannerDestinationRegistry.destinationFor('/'),
        PlannerDestinationRegistry.home,
      );
    });

    test('a nested route selects its own destination', () {
      expect(
        PlannerDestinationRegistry.destinationFor('/calendar/day'),
        PlannerDestinationRegistry.calendar,
      );
    });

    test('settings is a destination the shell can route to', () {
      expect(
        PlannerDestinationRegistry.destinationFor('/settings'),
        PlannerDestinationRegistry.settings,
      );
      expect(
        PlannerDestinationRegistry.defaults.any((d) => d.path == '/settings'),
        isFalse,
      );
    });

    test('every destination has a light icon and a filled icon', () {
      for (final destination in PlannerDestinationRegistry.all) {
        expect(destination.lightIcon, isNotNull);
        expect(destination.filledIcon, isNotNull);
        expect(destination.id, isNotEmpty);
        expect(destination.path, startsWith('/'));
      }
    });
  });

  group('PlannerNavigationShell', () {
    testWidgets('the shell draws its child without a router', (tester) async {
      await tester.pumpWidget(
        _host(PlannerNavigationShell(child: const Text('the hub'))),
      );
      expect(find.text('the hub'), findsOneWidget);
    });

    testWidgets('a wide shell draws a rail with its default destinations', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(PlannerNavigationShell(child: const Text('the hub'))),
      );

      // The default rail shows four destinations, each with a localised label.
      expect(find.byIcon(PhosphorIconsLight.squaresFour), findsOneWidget);
      expect(find.byIcon(PhosphorIconsLight.calendar), findsOneWidget);
      expect(find.byIcon(PhosphorIconsLight.graduationCap), findsOneWidget);
      expect(find.byIcon(PhosphorIconsLight.bowlFood), findsOneWidget);
      // The rail is not a NavigationBar.
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('a narrow shell draws a bottom bar instead of a rail', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(PlannerNavigationShell(child: const Text('the hub'))),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byIcon(PhosphorIconsLight.squaresFour), findsNothing);
    });

    testWidgets('a narrow shell draws no trigger of its own', (tester) async {
      // The routed pages carry their own create button, and the navigation
      // they wrap themselves in supplies one for the routes that do not. A
      // second button here stacked two on top of each other, so the shell
      // draws none and lets the page be the only one.
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(PlannerNavigationShell(child: const Text('the hub'))),
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('a narrow bar is themed from the Planner tokens', (tester) async {
      // The bar is a frosted iOS-style tab bar: the vibrant token paints the
      // surface behind a transparent NavigationBar, and the selection is an
      // accent wash in a pill. The theme is what is asserted.
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(PlannerNavigationShell(child: const Text('the hub'))),
      );

      final element = tester.element(find.byType(NavigationBar));
      final colors = plannerColorsOf(element);
      final data = tester.widget<NavigationBarTheme>(
        find.byType(NavigationBarTheme),
      ).data;

      expect(
        data.backgroundColor,
        Colors.transparent,
        reason: 'the frosted surface, not a card, paints the bar',
      );
      expect(data.indicatorColor, plannerWash(colors.accent, alpha: 0.22));
      final shape = data.indicatorShape;
      expect(
        shape is RoundedRectangleBorder &&
            shape.borderRadius == BorderRadius.circular(plannerPillRadius),
        isTrue,
        reason: 'the selection indicator must be a pill',
      );
      final labelStyle = data.labelTextStyle?.resolve(<WidgetState>{});
      expect(labelStyle?.overflow, TextOverflow.ellipsis,
          reason: 'a long destination word must be ellipsised, not wrapped');
    });

    testWidgets('a wide shell draws a rail and no bottom bar', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(PlannerNavigationShell(child: const Text('the hub'))),
      );

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('an empty destination list still draws the shell', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const PlannerNavigationShell(
            destinations: [],
            child: Text('the hub'),
          ),
        ),
      );

      expect(find.text('the hub'), findsOneWidget);
    });
  });
}
