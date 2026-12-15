/// Local storage for data parsed from the canteen pages.
library;

import 'dart:convert';

import 'package:flow/models/food_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where each parsed thing is kept until the next parse.
///
/// The canteens publish a menu per week and a restaurant list that changes
/// rarely, and the user opens the food tab often. Reaching the network every
/// time the tab is opened is slow and wasteful, so what a parse produced is
/// stored here and reused until the next parse replaces it.
///
/// The rule for the replacement is deliberate: a successful parse replaces
/// what is stored, and a failed parse leaves what is stored alone. So a phone
/// that cannot reach the canteen this morning still shows yesterday's menu and
/// says when it was fetched, rather than an empty list.
class FoodCache {
  const FoodCache(this._preferences);

  final SharedPreferences _preferences;

  /// Key the Torslanda menu is stored under.
  static const String torslandaMenuKey = 'foodMenu.torslanda';

  /// Key the Lindholmen restaurant list is stored under.
  static const String lindholmenRestaurantsKey = 'foodRestaurants.lindholmen';

  /// The stored Torslanda menu, or null when nothing has been parsed yet.
  FoodMenu? get torslandaMenu =>
      decodeFoodMenu(_preferences.getString(torslandaMenuKey));

  /// The stored Lindholmen restaurants, empty when nothing has been parsed.
  List<FoodRestaurant> get lindholmenRestaurants =>
      FoodRestaurant.decode(_preferences.getString(lindholmenRestaurantsKey));

  /// Stores [menu], replacing whatever was stored before it.
  ///
  /// Write failures are not raised: a menu that could not be cached is still
  /// shown for the session, and the next parse produces another one.
  Future<void> saveTorslandaMenu(FoodMenu menu) async {
    await _preferences.setString(
      torslandaMenuKey,
      jsonEncode(menu.toJson()),
    );
  }

  /// Stores [restaurants], replacing whatever was stored before it.
  Future<void> saveLindholmenRestaurants(
    List<FoodRestaurant> restaurants,
  ) async {
    await _preferences.setString(
      lindholmenRestaurantsKey,
      FoodRestaurant.encodeList(restaurants),
    );
  }

  /// Forgets everything the canteens published.
  ///
  /// Used when the user asks to start over, and by tests, which need a cache
  /// that does not outlive them.
  Future<void> clear() async {
    await _preferences.remove(torslandaMenuKey);
    await _preferences.remove(lindholmenRestaurantsKey);
  }
}