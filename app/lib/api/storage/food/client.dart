/// Fetches and parses the two canteen sources the app reads.
library;

import 'dart:convert';

import 'package:flow/models/food_menu.dart';
import 'package:flow/models/school_location.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

/// The page that publishes Torslanda's canteen menu.
const String torslandaMenuUrl = 'https://www.nordrest.se/restaurang/restaurang-traffpunkten';

/// The page that publishes the Lindholmen restaurants and their map.
const String lindholmenRestaurantsUrl = 'https://mat.oscarj.se/';

/// A failure to read a canteen page.
class FoodException implements Exception {
  const FoodException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'FoodException: $message';
}

/// What the app can read from the canteens.
///
/// An interface rather than a class, so the parsers can be tested against a
/// saved copy of each page and a caller can be given a fake.
abstract interface class FoodClient {
  /// The week of Torslanda's menu, for the language [languageCode].
  ///
  /// Passes [languageCode] as the page's own language order, so a dish
  /// description arrives in the language the user reads in rather than always
  /// in Swedish.
  Future<FoodMenu> fetchTorslandaMenu({String languageCode = 'sv'});

  /// Every restaurant the Lindholmen page lists, with its position.
  Future<List<FoodRestaurant>> fetchLindholmenRestaurants();
}

/// The client that talks to the two pages.
final class HttpFoodClient implements FoodClient {
  const HttpFoodClient({this.httpClient});

  final http.Client? httpClient;

  @override
  Future<FoodMenu> fetchTorslandaMenu({String languageCode = 'sv'}) async {
    final html = await _get(torslandaMenuUrl);
    final menu = parseTorslandaMenu(
      html,
      languageCode: languageCode,
      isoWeek: _isoWeekOf(DateTime.now()).$1,
      isoWeekYear: _isoWeekOf(DateTime.now()).$2,
    );
    if (menu == null) {
      throw const FoodException(
        'The Torslanda canteen page did not contain a menu.',
      );
    }
    return menu;
  }

  @override
  Future<List<FoodRestaurant>> fetchLindholmenRestaurants() async {
    final html = await _get(lindholmenRestaurantsUrl);
    return parseLindholmenRestaurants(html);
  }

  Future<String> _get(String url) async {
    final client = httpClient ?? http.Client();
    try {
      final response = await client
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw FoodException(
          'The page returned ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }
      return utf8.decode(response.bodyBytes, allowMalformed: true);
    } finally {
      if (httpClient == null) client.close();
    }
  }
}

/// Parses the Torslanda canteen page into a menu.
///
/// The page is built by the "castit" plugin, which writes one `<section>` per
/// day and a separate one for the week's specials. Each day section holds its
/// weekday in a `data-sv`/`data-en` pair, and each dish its own, so the menu can
/// be read in the language the user asked for without a second request.
///
/// Returns null when the page holds no day at all, which is how a page that has
/// changed its markup shows up rather than as a wrong menu.
FoodMenu? parseTorslandaMenu(
  String html, {
  required String languageCode,
  required int isoWeek,
  required int isoWeekYear,
}) {
  final document = html_parser.parse(html);
  final days = <FoodMenuDay>[];

  for (final section in document.querySelectorAll('section.castit-day')) {
    // The week's specials are not a day: they are a column of dishes that run
    // across the week, and putting them under a weekday would tell the user a
    // dish is served on a day it is not.
    final classes = section.className.split(RegExp(r'\s+'));
    if (classes.contains('castit-week-specials-column')) continue;

    final titleElement = section.querySelector('.castit-day__title');
    if (titleElement == null) continue;
    final weekday = _weekdayNumber(titleElement);
    if (weekday == null) continue;

    final hasTodayBadge =
        section.querySelector('.castit-day__badge') != null;
    final dishes = <FoodDish>[];
    for (final wrap in section.querySelectorAll('.castit-dish-wrap')) {
      final header = wrap.querySelector('.castit-dish-header');
      final category = _localizedText(header, languageCode);
      final dishElement = wrap.querySelector('.castit-dish');
      if (dishElement == null) continue;
      final title = _localizedText(
        dishElement.querySelector('.castit-dish__title'),
        languageCode,
      );
      if (title.isEmpty) continue;
      dishes.add(
        FoodDish(
          title: title,
          description: _localizedText(
            dishElement.querySelector('.castit-dish__desc'),
            languageCode,
          ),
          category: category,
        ),
      );
    }

    days.add(
      FoodMenuDay(
        weekday: weekday,
        dishes: List<FoodDish>.unmodifiable(dishes),
        isToday: hasTodayBadge,
      ),
    );
  }

  if (days.isEmpty) return null;
  days.sort((left, right) => left.weekday.compareTo(right.weekday));

  return FoodMenu(
    campus: SchoolLocation.torslanda.index,
    isoWeek: isoWeek,
    isoWeekYear: isoWeekYear,
    days: List<FoodMenuDay>.unmodifiable(days),
    fetchedAt: DateTime.now(),
  );
}

/// Parses the Lindholmen page into its restaurants.
///
/// The page is a single Leaflet map whose restaurants arrive as a JavaScript
/// array in a `<script>` tag. The array is well-formed JSON, so it is read
/// directly rather than through the DOM: the list is the data, and the map is
/// a view of it.
List<FoodRestaurant> parseLindholmenRestaurants(String html) {
  final match = RegExp(
    r'const\s+markers\s*=\s*(\[.*?\]);',
    dotAll: true,
  ).firstMatch(html);
  if (match == null) return const [];

  final dynamic decoded;
  try {
    decoded = jsonDecode(match.group(1)!);
  } on FormatException {
    return const [];
  }
  if (decoded is! List) return const [];

  final restaurants = <FoodRestaurant>[];
  for (final entry in decoded) {
    if (entry is! Map) continue;
    final name = entry['name'];
    final latitude = entry['lat'];
    final longitude = entry['lng'];
    if (name is! String || name.isEmpty) continue;
    if (latitude is! num || longitude is! num) continue;
    restaurants.add(
      FoodRestaurant(
        id: entry['id'] is int ? entry['id'] as int : 0,
        name: name,
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
        rating: entry['rating'] is num ? (entry['rating'] as num).toDouble() : 0,
        campus: FoodRestaurant.campusForLongitude(longitude.toDouble()),
      ),
    );
  }
  restaurants.sort(FoodRestaurant.compareByName);
  return List<FoodRestaurant>.unmodifiable(restaurants);
}

/// The weekday a day section is for, read from its title.
///
/// The title carries the weekday in both Swedish and English, so the section is
/// read in whichever of the two it has rather than in the requested language:
/// the weekday is a label for the day, not content the user reads.
int? _weekdayNumber(Element title) {
  for (final span in title.querySelectorAll('span.castit-i18n')) {
    final swedish = span.attributes['data-sv'];
    final weekday = _weekdayFromLabel(swedish);
    if (weekday != null) return weekday;
    final english = span.attributes['data-en'];
    final fromEnglish = _weekdayFromLabel(english);
    if (fromEnglish != null) return fromEnglish;
  }
  return null;
}

/// The text of [element] in [languageCode], falling back to whatever it has.
///
/// The page publishes `data-sv` and `data-en` on each i18n span, so the right
/// one is taken when it exists and the visible text is the fallback, because a
/// span without either attribute still holds the dish's name.
String _localizedText(Element? element, String languageCode) {
  if (element == null) return '';
  final languageAttribute = languageCode == 'en' ? 'data-en' : 'data-sv';

  // The page puts the same translated pair on the element and on the span
  // inside it, so the element's own value is tried first and the span's second.
  final own = element.attributes[languageAttribute];
  if (own != null && own.trim().isNotEmpty) return own.trim();

  final span = element.querySelector('span.castit-i18n');
  if (span != null) {
    final nested = span.attributes[languageAttribute];
    if (nested != null && nested.trim().isNotEmpty) return nested.trim();
    final text = _collapseWhitespace(span.text);
    if (text.isNotEmpty) return text;
  }

  return _collapseWhitespace(element.text);
}

int? _weekdayFromLabel(String? label) {
  if (label == null) return null;
  final normalized = _collapseWhitespace(label).toLowerCase();
  const labels = <String, int>{
    'mandag': 1,
    'tisdag': 2,
    'onsdag': 3,
    'torsdag': 4,
    'fredag': 5,
    'lordag': 6,
    'sondag': 7,
    'monday': 1,
    'tuesday': 2,
    'wednesday': 3,
    'thursday': 4,
    'friday': 5,
    'saturday': 6,
    'sunday': 7,
  };
  return labels[normalized];
}

String _collapseWhitespace(String value) => value
    .replaceAll('\u00a0', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// The ISO week and week-year of [date], Monday first.
(int, int) _isoWeekOf(DateTime date) {
  final thursday = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).add(Duration(days: DateTime.thursday - date.weekday));
  final firstThursday = DateTime.utc(thursday.year, 1, 4);
  final firstMonday = firstThursday.subtract(
    Duration(days: firstThursday.weekday - 1),
  );
  return (thursday.difference(firstMonday).inDays ~/ 7 + 1, thursday.year);
}