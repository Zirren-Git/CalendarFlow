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
  ///
  /// Each page is resolved for itself. A single shared Future.wait rejects as
  /// soon as either future fails, which used to throw away a menu that had in
  /// fact parsed, so a dropped Lindholmen page cost the user the fresh
  /// Torslanda menu as well. Both outcomes are also what the cache is written
  /// from, so a page that failed keeps what is stored rather than blanking it.
  Future<void> refresh() async {
    if (state.loading) return;
    emit(state.copyWith(loading: true, error: null));

    final outcomes = await Future.wait<_Outcome<Object>>([
      _attempt(client.fetchTorslandaMenu),
      _attempt(client.fetchLindholmenRestaurants),
    ]);

    final menu = outcomes[0].value as FoodMenu?;
    final restaurants = outcomes[1].value as List<FoodRestaurant>?;
    // Both failures are kept rather than one replacing the other, so the user
    // is told which campus could not be reached.
    final errors = <String>[
      for (final failure in outcomes.map((outcome) => outcome.error)) ?failure,
    ];

    // A successful parse replaces what is stored, so the next open reads the
    // fresh menu rather than the one it read before. A failed one leaves what
    // is stored alone. The write used to be skipped when the new restaurant
    // list had the same count as the stored one, which silently kept a stale
    // list whenever a restaurant was renamed or moved without adding one.
    if (menu != null) {
      await cache.saveTorslandaMenu(menu);
    }
    if (restaurants != null) {
      await cache.saveLindholmenRestaurants(restaurants);
    }

    emit(
      state.copyWith(
        torslandaMenu: menu ?? state.torslandaMenu,
        lindholmenRestaurants: restaurants ?? state.lindholmenRestaurants,
        loading: false,
        error: errors.isEmpty ? null : errors.join('  '),
        loadedAt: errors.isEmpty ? DateTime.now() : state.loadedAt,
      ),
    );
  }

  /// Records which campus the user is at, so the tab defaults to it.
  void setHomeCampus(SchoolLocation campus) {
    if (campus == state.homeCampus) return;
    emit(state.copyWith(homeCampus: campus));
  }
}

/// The result of reading one page: either what it published or why it did not.
///
/// The two canteen pages fail independently, so a caller has to be able to
/// tell "this page had nothing this week" from "this page could not be read"
/// without the other page's result being lost.
final class _Outcome<T> {
  const _Outcome.success(this.value) : error = null;
  const _Outcome.failure(this.error) : value = null;

  final T? value;
  final String? error;
}

/// Runs [read], turning a failure into an [_Outcome] rather than a rejection.
///
/// This is what lets the two pages be started together without one failure
/// discarding the other's result.
Future<_Outcome<Object>> _attempt<T>(Future<T> Function() read) async {
  try {
    return _Outcome.success(await read());
  } catch (failure) {
    return _Outcome.failure(
      failure is FoodException ? failure.message : failure.toString(),
    );
  }
}
