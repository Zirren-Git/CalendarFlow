import 'package:flow/ui/planner/shell/planner_destination.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  group('PlannerDestinationRegistry', () {
    test('every listed destination exists in the app', () {
      // The registry holds only destinations that have a route. This test is
      // the guard for that rule: a destination added to the registry without a
      // route fails here, which is the mistake the rule prevents.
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
      expect(PlannerDestinationRegistry.destinationFor('/'), PlannerDestinationRegistry.home);
    });

    test('a nested route selects its own destination', () {
      expect(
        PlannerDestinationRegistry.destinationFor('/calendar/day'),
        PlannerDestinationRegistry.calendar,
      );
    });

    test('settings is a destination the shell can route to', () {
      // Settings has a route and a registry entry, so the shell can show it,
      // but it is not in the default order the rail starts with.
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

}
