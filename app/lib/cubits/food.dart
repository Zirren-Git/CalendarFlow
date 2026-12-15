/// Loads the two canteens' menus and keeps what it parsed.
library;

import 'package:flow/api/storage/food/cache.dart';
import 'package:flow/api/storage/food/client.dart';
import 'package:flow/models/food_menu.dart';
import 'package:flow/models/school_location.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Everything the food tab shows, in one state.
///
/// The state holds what was parsed, not only what is being parsed: the tab is
/// opened often and closed quickly, and a screenful of yesterday's menu with a
/// line saying when it was fetched answers the question while the network is
/// still working.
final class FoodState {
  const FoodState({
    this.torslandaMenu,
    this.lindholmenRestaurants = const [],
    this.homeCampus = SchoolLocation.torslanda,
    this.loading = false,
    this.error,
    this.loadedAt,
  });

  /// The Torslanda menu, from the cache or the last parse.
  final FoodMenu? torslandaMenu;

  /// The Lindholmen restaurants, from the cache or the last parse.
  final List<FoodRestaurant> lindholmenRestaurants;

  /// The campus the user is at, which decides the tab the food screen opens on.
  final SchoolLocation homeCampus;

  /// Whether a parse is running.
  final bool loading;

  /// Why the last parse failed, or null when it did not.
  final String? error;

  /// When the data currently shown was fetched.
  final DateTime? loadedAt;

  /// Whether anything is available to show.
  bool get hasData =>
      torslandaMenu != null || lindholmenRestaurants.isNotEmpty;

  FoodState copyWith({
    FoodMenu? torslandaMenu,
    List<FoodRestaurant>? lindholmenRestaurants,
    SchoolLocation? homeCampus,
    bool? loading,
    Object? error = _unset,
    Object? loadedAt = _unset,
  }) => FoodState(
    torslandaMenu: torslandaMenu ?? this.torslandaMenu,
    lindholmenRestaurants:
        lindholmenRestaurants ?? this.lindholmenRestaurants,
    homeCampus: homeCampus ?? this.homeCampus,
    loading: loading ?? this.loading,
    error: identical(error, _unset) ? this.error : error as String?,
    loadedAt: identical(loadedAt, _unset)
        ? this.loadedAt
        : loadedAt as DateTime?,
  );

  static const Object _unset = Object();
}

/// Reads the two canteen pages and caches what they published.
///
/// A parse replaces what is stored, and a parse that fails leaves it alone, so
/// the user always sees something rather than an empty list after a dropped
/// connection.
final class FoodCubit extends Cubit<FoodState> {
  FoodCubit({required this.client, required this.cache})
    : super(const FoodState());

  final FoodClient client;
  final FoodCache cache;

  /// Loads what was parsed before, without reaching the network.
  ///
  /// Called when the tab is opened, so the cached menu is there immediately.
  void loadCached() {
    final menu = cache.torslandaMenu;
    final restaurants = cache.lindholmenRestaurants;
    if (menu == null && restaurants.isEmpty) return;
    emit(
      state.copyWith(
        torslandaMenu: menu,
        lindholmenRestaurants: restaurants,
        loadedAt: menu?.fetchedAt ?? state.loadedAt,
        error: null,
      ),
    );
  }

  /// Parses both pages, replacing what is stored.
  ///
  /// Both parses start together, because the tab shows both campuses and
  /// waiting for the first to finish before asking for the second would double
  /// the wait for no reason.
  Future<void> refresh() async {
    if (state.loading) return;
    emit(state.copyWith(loading: true, error: null));

    FoodMenu? menu;
    List<FoodRestaurant> restaurants = state.lindholmenRestaurants;
    String? error;
    try {
      final results = await Future.wait<Object>([
        client.fetchTorslandaMenu(),
        client.fetchLindholmenRestaurants(),
      ]);
      menu = results[0] as FoodMenu;
      restaurants = results[1] as List<FoodRestaurant>;
    } catch (failure) {
      error = _errorMessage(failure);
    }

    // A successful parse replaces what is stored, so the next open reads the
    // fresh menu rather than the one it read before.
    if (menu != null) {
      await cache.saveTorslandaMenu(menu);
    }
    if (menu != null || restaurants.length != state.lindholmenRestaurants.length) {
      await cache.saveLindholmenRestaurants(restaurants);
    }

    emit(
      state.copyWith(
        torslandaMenu: menu ?? state.torslandaMenu,
        lindholmenRestaurants: restaurants,
        loading: false,
        error: error,
        loadedAt: error == null ? DateTime.now() : state.loadedAt,
      ),
    );
  }

  /// Records which campus the user is at, so the tab defaults to it.
  void setHomeCampus(SchoolLocation campus) {
    if (campus == state.homeCampus) return;
    emit(state.copyWith(homeCampus: campus));
  }
}

String _errorMessage(Object error) {
  if (error is FoodException) return error.message;
  return error.toString();
}