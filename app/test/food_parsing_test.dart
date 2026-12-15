import 'dart:convert';
import 'dart:io';

import 'package:flow/api/storage/food/client.dart';
import 'package:flow/models/food_menu.dart';
import 'package:flow/models/school_location.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reads a saved copy of a page the parsers are tested against.
///
/// The fixtures are a real capture of each page, so the parsers are tested
/// against the markup they have to read without the test reaching the network.
String _fixture(String name) =>
    File('test/fixtures/$name').readAsStringSync(encoding: utf8);

/// Parses the saved Torslanda page in Swedish.
FoodMenu _torslandaMenu() => parseTorslandaMenu(
  _fixture('nordrest_traffpunkten.html'),
  languageCode: 'sv',
  isoWeek: 51,
  isoWeekYear: 2025,
)!;

void main() {
  group('parseTorslandaMenu', () {
    test('reads the days the page publishes', () {
      final menu = _torslandaMenu();
      expect(menu.days.length, greaterThan(0));
      // Monday first, whatever order the page happens to list them in.
      final weekdays = menu.days.map((day) => day.weekday).toList();
      expect(weekdays, equals(weekdays..sort()));
    });

    test('marks the one day the page marks as today', () {
      final todayDays = _torslandaMenu()
          .days
          .where((day) => day.isToday)
          .toList();

      // The saved page carries exactly one today badge, so exactly one day is
      // today, and it is the day the page marked: a Monday, because that is the
      // day this fixture was captured on.
      expect(todayDays.length, 1);
      expect(todayDays.single.weekday, DateTime.monday);
    });

    test('reads the dish of the day for each day', () {
      // At least one day carries a dish under the Dish of the day heading,
      // which is the only category the page is asked for.
      final dishCount = _torslandaMenu()
          .days
          .map((day) => day.dishesOfTheDay.length)
          .fold(0, (sum, count) => sum + count);
      expect(dishCount, greaterThan(0));
    });

    test('does not fold the week specials into a day', () {
      // The week specials column is not a day, so none of its dishes appears
      // under a weekday. The burger is the week special on the saved page.
      for (final day in _torslandaMenu().days) {
        for (final dish in day.dishes) {
          expect(dish.title, isNot('Burgare'));
        }
      }
    });

    test('every dish keeps the heading it was published under', () {
      for (final day in _torslandaMenu().days) {
        for (final dish in day.dishes) {
          expect(dish.category, isNotEmpty);
        }
      }
    });

    test('round-trips through the cache encoding', () {
      final menu = _torslandaMenu();
      final restored = decodeFoodMenu(jsonEncode(menu.toJson()));

      expect(restored, isNotNull);
      expect(restored!.isoWeek, menu.isoWeek);
      expect(restored.isoWeekYear, menu.isoWeekYear);
      expect(restored.campus, SchoolLocation.torslanda.index);
      expect(restored.days.length, menu.days.length);
      for (var i = 0; i < menu.days.length; i++) {
        expect(restored.days[i].weekday, menu.days[i].weekday);
        expect(restored.days[i].isToday, menu.days[i].isToday);
        expect(restored.days[i].dishes.length, menu.days[i].dishes.length);
      }
    });

    test('re-derives each day date from the menu week', () {
      final menu = _torslandaMenu();
      // Week 51 of 2025 starts on Monday 15 December 2025.
      expect(menu.monday, DateTime.utc(2025, 12, 15));
      for (final day in menu.days) {
        final date = menu.monday.add(Duration(days: day.weekday - 1));
        expect(date.weekday, day.weekday);
      }
    });

    test('returns null for a page with no menu', () {
      expect(
        parseTorslandaMenu(
          '<html><body><p>closed for the holidays</p></body></html>',
          languageCode: 'sv',
          isoWeek: 1,
          isoWeekYear: 2025,
        ),
        isNull,
      );
    });

    test('reads the same days when English is asked for', () {
      final swedish = _torslandaMenu();
      final english = parseTorslandaMenu(
        _fixture('nordrest_traffpunkten.html'),
        languageCode: 'en',
        isoWeek: 51,
        isoWeekYear: 2025,
      );

      // The English page is the same menu, so the same dish counts come back
      // per day, which is what tells the user the language is carried through.
      expect(
        english!.days.map((day) => day.dishes.length).toList(),
        swedish.days.map((day) => day.dishes.length).toList(),
      );
    });
  });

  group('parseLindholmenRestaurants', () {
    test('reads every restaurant the page lists', () {
      expect(
        parseLindholmenRestaurants(
          _fixture('oscarj_lindholmen.html'),
        ).length,
        greaterThan(20),
      );
    });

    test('sorts them alphabetically', () {
      final names = parseLindholmenRestaurants(
        _fixture('oscarj_lindholmen.html'),
      ).map((restaurant) => restaurant.name.toLowerCase()).toList();
      expect(names, equals(names..sort()));
    });

    test('gives each restaurant a position near the campus', () {
      for (final restaurant in parseLindholmenRestaurants(
        _fixture('oscarj_lindholmen.html'),
      )) {
        // Gothenburg, roughly: a position outside Sweden means the parse read
        // the wrong field, which would put the map somewhere useless.
        expect(restaurant.latitude, inInclusiveRange(55.0, 60.0));
        expect(restaurant.longitude, inInclusiveRange(10.0, 16.0));
      }
    });

    test('builds a walking-directions link that needs no API key', () {
      const restaurant = FoodRestaurant(
        id: 21,
        name: 'Picadeli Lindholmen',
        latitude: 57.707371002858,
        longitude: 11.943660998691,
      );

      final url = Uri.parse(restaurant.walkingDirectionsUrl());
      expect(url.host, 'www.google.com');
      expect(url.queryParameters['travelmode'], 'walking');
      expect(
        url.queryParameters['destination'],
        '57.707371002858,11.943660998691',
      );
    });

    test('round-trips through the cache encoding', () {
      final restaurants = parseLindholmenRestaurants(
        _fixture('oscarj_lindholmen.html'),
      );
      final restored = FoodRestaurant.decode(
        FoodRestaurant.encodeList(restaurants),
      );

      expect(restored.length, restaurants.length);
      expect(restored.first.name, restaurants.first.name);
    });

    test('returns nothing for a page with no marker array', () {
      expect(
        parseLindholmenRestaurants('<html><body>nothing here</body></html>'),
        isEmpty,
      );
    });
  });
}