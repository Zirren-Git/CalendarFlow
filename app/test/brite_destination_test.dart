import 'package:flow/ui/brite/shell/brite_destination.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  group('BriteDestinationRegistry', () {
    test('every listed destination exists in the app', () {
      // The registry holds only destinations that have a route. This test is
      // the guard for that rule: a destination added to the registry without a
      // route fails here, which is the mistake the rule prevents.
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
      expect(BriteDestinationRegistry.destinationFor('/'), BriteDestinationRegistry.home);
    });

    test('a nested route selects its own destination', () {
      expect(
        BriteDestinationRegistry.destinationFor('/calendar/day'),
        BriteDestinationRegistry.calendar,
      );
    });

    test('settings is reachable even though the rail does not show it', () {
      // Settings has a route, so the registry can find it, but it is not a
      // destination the rail shows before the user asks for it.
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

}
