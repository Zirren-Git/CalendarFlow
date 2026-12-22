/// What the school's two canteens serve, and where they are.
library;

import 'dart:convert';
import 'school_location.dart';

/// Encoding used for a menu that has been cached. A menu is small enough that
/// SharedPreferences holds it whole, and a JSON string keeps the cache readable
/// when it has to be inspected.
typedef FoodMenuJson = String;

/// One dish on one day, with the heading it is served under.
///
/// The canteen serves several dishes per day under headings such as "Dish of
/// the day" and "Green". The heading is kept, because the user asked for the
/// dish of the day and that has to be visible for the filtering to be honest.
class FoodDish {
  const FoodDish({required this.title, this.description, this.category = ''});

  final String title;

  /// How the dish is prepared, when the source publishes it.
  final String? description;

  /// The heading the dish sits under on the canteen's own page.
  final String category;

  /// Whether this is the dish the user asked to see.
  ///
  /// Compared with the whitespace collapsed, because the canteen writes the
  /// heading as `DIsh of the day` on some days and `Dish of the day` on others.
  bool get isDishOfTheDay =>
      category.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim() ==
      'dish of the day';

  factory FoodDish.fromJson(Map<String, dynamic> json) => FoodDish(
    title: json['title'] is String ? json['title'] as String : '',
    description: json['description'] as String?,
    category: json['category'] is String ? json['category'] as String : '',
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'description': description,
    'category': category,
  };
}

/// One day of one canteen's menu.
///
/// Only the weekday is stored, not the date: the menu belongs to an ISO week,
/// and a weekday derives its date from that week. A menu that has been cached
/// therefore still lines up with the calendar after it is read back.
class FoodMenuDay {
  const FoodMenuDay({
    required this.weekday,
    required this.dishes,
    this.isToday = false,
  });

  /// ISO weekday: 1 is Monday through 7 is Sunday.
  final int weekday;

  /// Every dish the canteen published for this day, in source order.
  final List<FoodDish> dishes;

  /// Whether the canteen's own page marks this day as today.
  final bool isToday;

  /// The dishes of this day that are the day's dish.
  List<FoodDish> get dishesOfTheDay =>
      dishes.where((dish) => dish.isDishOfTheDay).toList(growable: false);

  factory FoodMenuDay.fromJson(Map<String, dynamic> json) => FoodMenuDay(
    weekday: json['weekday'] is int ? json['weekday'] as int : 1,
    dishes:
        (json['dishes'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map(FoodDish.fromJson)
            .toList(growable: false) ??
        const <FoodDish>[],
    isToday: json['isToday'] == true,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'weekday': weekday,
    'dishes': [for (final dish in dishes) dish.toJson()],
    'isToday': isToday,
  };
}

/// A whole week of one canteen's menu.
class FoodMenu {
  const FoodMenu({
    required this.campus,
    required this.isoWeek,
    required this.isoWeekYear,
    required this.days,
    required this.fetchedAt,
  });

  /// Which campus this menu is for, as the index of a [SchoolLocation] value.
  ///
  /// Stored as an int so a campus that is later renamed in the model does not
  /// make a cached menu unreadable.
  final int campus;

  /// ISO week number the menu covers.
  final int isoWeek;

  /// ISO week-year, which can differ from the calendar year at New Year.
  final int isoWeekYear;

  /// The days the canteen published, Monday first.
  final List<FoodMenuDay> days;

  /// When this menu was last fetched from the canteen's page.
  final DateTime fetchedAt;

  /// The Monday of the week this menu covers.
  DateTime get monday => _isoWeekMonday(isoWeek, isoWeekYear);

  /// Whether this menu is for the week [date] falls in.
  ///
  /// A stale menu is still worth showing, but the page has to know it is stale
  /// so it can say so rather than presenting last week's lunch as today's.
  bool coversWeekOf(DateTime date) {
    final today = DateTime.utc(date.year, date.month, date.day);
    final mondayOfWeek = today.subtract(Duration(days: today.weekday - 1));
    return mondayOfWeek == monday;
  }

  /// The day of this menu that [date] falls on, or null when the menu has no
  /// entry for it.
  FoodMenuDay? dayFor(DateTime date) {
    for (final day in days) {
      if (day.weekday == date.weekday) return day;
    }
    return null;
  }

  factory FoodMenu.fromJson(Map<String, dynamic> json) => FoodMenu(
    campus: json['campus'] is int ? json['campus'] as int : 0,
    isoWeek: json['isoWeek'] is int ? json['isoWeek'] as int : 1,
    isoWeekYear: json['isoWeekYear'] is int ? json['isoWeekYear'] as int : 1970,
    days:
        (json['days'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map(FoodMenuDay.fromJson)
            .toList(growable: false) ??
        const <FoodMenuDay>[],
    fetchedAt:
        DateTime.tryParse('${json['fetchedAt']}') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'campus': campus,
    'isoWeek': isoWeek,
    'isoWeekYear': isoWeekYear,
    'days': [for (final day in days) day.toJson()],
    'fetchedAt': fetchedAt.toIso8601String(),
  };

  /// The Monday of ISO week [week] of [weekYear].
  ///
  /// ISO week 1 of a year is the week that holds 4 January, which is the
  /// convention the school's own week numbering uses.
  static DateTime _isoWeekMonday(int week, int weekYear) {
    final fourthOfJanuary = DateTime.utc(weekYear, 1, 4);
    final firstMonday = fourthOfJanuary.subtract(
      Duration(days: fourthOfJanuary.weekday - 1),
    );
    final monday = firstMonday.add(Duration(days: (week - 1) * 7));
    return DateTime.utc(monday.year, monday.month, monday.day);
  }
}

/// A restaurant on the Lindholmen map.
class FoodRestaurant {
  const FoodRestaurant({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.rating = 0,
    this.campus = SchoolLocation.lindholmen,
  });

  /// Identifier the source uses for this restaurant, used to build links.
  final int id;
  final String name;
  final double latitude;
  final double longitude;

  /// Rating out of five, or 0 when the source has none for it.
  final double rating;

  /// The campus this restaurant sits on. The source labels nothing, the
  /// position does: the Volvo Cars campus cluster in Torslanda sits west of
  /// [torslandaLongitudeLimit], everything else east of it.
  final SchoolLocation campus;

  /// Longitude in degrees west of which a restaurant belongs to the Volvo
  /// Cars campus in Torslanda rather than to the Lindholmen side. The four
  /// campus restaurants cluster near 11.83-11.87 while every city and
  /// Lindholmen restaurant sits east of 11.91.
  static const double torslandaLongitudeLimit = 11.90;

  /// The campus [longitude] falls on.
  static SchoolLocation campusForLongitude(double longitude) =>
      longitude < torslandaLongitudeLimit
      ? SchoolLocation.torslanda
      : SchoolLocation.lindholmen;

  factory FoodRestaurant.fromJson(Map<String, dynamic> json) =>
      FoodRestaurant(
        id: json['id'] is int ? json['id'] as int : 0,
        name: json['name'] is String ? json['name'] as String : '',
        latitude: (json['latitude'] is num ? json['latitude'] as num : 0)
            .toDouble(),
        longitude:
            (json['longitude'] is num ? json['longitude'] as num : 0)
                .toDouble(),
        rating:
            (json['rating'] is num ? json['rating'] as num : 0).toDouble(),
        campus: json['campus'] is int &&
                (json['campus'] as int) >= 0 &&
                (json['campus'] as int) < SchoolLocation.values.length
            ? SchoolLocation.values[json['campus'] as int]
            : campusForLongitude(
                (json['longitude'] is num ? json['longitude'] as num : 0)
                    .toDouble(),
              ),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    'rating': rating,
    'campus': campus.index,
  };

  /// Google Maps walking directions to this restaurant.
  ///
  /// Built as a URL rather than through the Directions API, because the URL
  /// works from any device with a browser or the Maps app installed and needs
  /// no API key, which the Directions API would require.
  String walkingDirectionsUrl() {
    final destination = Uri.encodeComponent('$latitude,$longitude');
    return 'https://www.google.com/maps/dir/?api=1&destination=$destination'
        '&travelmode=walking';
  }

  /// Sorting key for the list: alphabetical, so a name the user scanned once is
  /// where they expect it next time.
  static int compareByName(FoodRestaurant left, FoodRestaurant right) {
    final comparison = left.name.toLowerCase().compareTo(
      right.name.toLowerCase(),
    );
    if (comparison != 0) return comparison;
    return left.id.compareTo(right.id);
  }

  static String encodeList(List<FoodRestaurant> restaurants) =>
      jsonEncode([for (final restaurant in restaurants) restaurant.toJson()]);

  static List<FoodRestaurant> decode(String? source) {
    if (source == null || source.isEmpty) return const [];
    try {
      final decoded = jsonDecode(source);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(FoodRestaurant.fromJson)
          .toList(growable: false);
    } on FormatException {
      return const [];
    }
  }
}

/// Decodes a cached menu, returning null when there is none or it is damaged.
///
/// A damaged cache is treated as an empty one rather than as an error: the next
/// fetch replaces it, and a stale menu is better than a crash.
FoodMenu? decodeFoodMenu(String? source) {
  if (source == null || source.isEmpty) return null;
  try {
    final decoded = jsonDecode(source);
    if (decoded is! Map) return null;
    return FoodMenu.fromJson(Map<String, dynamic>.from(decoded));
  } on FormatException {
    return null;
  }
}