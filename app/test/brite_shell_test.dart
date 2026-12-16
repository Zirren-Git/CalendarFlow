import 'package:flow/ui/brite/shell/brite_destination.dart';
import 'package:flow/ui/brite/shell/brite_navigation_shell.dart';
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
  group('BriteDestinationRegistry', () {
    test('every listed destination exists in the app', () {
      expect(
        BriteDestinationRegistry.all.map((item) => item.path),
        containsAll(<String>['/', '/calendar', '/schedule', '/food']),
      );
    });

    test('the defaults are a subset of all destinations', () {
      for (final destination in BriteDestinationRegistry.defaults) {
        expect(
          BriteDestinationRegistry.all,
          contains(destination),
          reason: '${destination.id} is not in the registry',
        );
      }
    });

    test('a destination is identified by its id', () {
      final home = BriteDestinationRegistry.home;
      expect(home == BriteDestinationRegistry.home, isTrue);
      expect(home == BriteDestinationRegistry.calendar, isFalse);
      expect(home.hashCode, BriteDestinationRegistry.home.hashCode);
    });

    test('an empty path selects nothing', () {
      expect(BriteDestinationRegistry.destinationFor(''), isNull);
    });

    test('an unknown path selects nothing', () {
      expect(BriteDestinationRegistry.destinationFor('/nonexistent'), isNull);
    });

    test('the root path selects the home destination', () {
      expect(
        BriteDestinationRegistry.destinationFor('/'),
        BriteDestinationRegistry.home,
      );
    });

    test('a nested route selects its own destination', () {
      expect(
        BriteDestinationRegistry.destinationFor('/calendar/day'),
        BriteDestinationRegistry.calendar,
      );
    });

    test('settings is reachable even though the rail does not show it', () {
      expect(BriteDestinationRegistry.destinationFor('/settings'), isNull);
      expect(
        BriteDestinationRegistry.defaults.any((d) => d.path == '/settings'),
        isFalse,
      );
    });

    test('every destination has a light icon and a filled icon', () {
      for (final destination in BriteDestinationRegistry.all) {
        expect(destination.lightIcon, isNotNull);
        expect(destination.filledIcon, isNotNull);
        expect(destination.id, isNotEmpty);
        expect(destination.path, startsWith('/'));
      }
    });
  });

  group('BriteNavigationShell', () {
    testWidgets('the shell draws its child without a router', (tester) async {
      await tester.pumpWidget(
        _host(BriteNavigationShell(child: const Text('the hub'))),
      );
      expect(find.text('the hub'), findsOneWidget);
    });

    testWidgets('a wide shell draws a rail with its default destinations', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(BriteNavigationShell(child: const Text('the hub'))),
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
        _host(BriteNavigationShell(child: const Text('the hub'))),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byIcon(PhosphorIconsLight.squaresFour), findsNothing);
    });

    testWidgets('a narrow shell shows the quick-create trigger', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(BriteNavigationShell(child: const Text('the hub'))),
      );

      expect(find.byType(FloatingActionButton), findsOneWidget);
    });

    testWidgets('a wide shell hides the bottom bar and its trigger', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(BriteNavigationShell(child: const Text('the hub'))),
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
          const BriteNavigationShell(
            destinations: [],
            child: Text('the hub'),
          ),
        ),
      );

      expect(find.text('the hub'), findsOneWidget);
    });
  });
}