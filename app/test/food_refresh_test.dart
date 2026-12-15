import 'package:flow/api/storage/food/cache.dart';
import 'package:flow/api/storage/food/client.dart';
import 'package:flow/cubits/food.dart';
import 'package:flow/models/food_menu.dart';
import 'package:flutter_test/flutter_test.dart';

/// A cache that records what was written and starts from what it is given.
///
/// Which writes happen is the point of these tests, so the counts are part of
/// the fake rather than something inferred afterwards.
final class _FakeCache implements FoodCache {
  _FakeCache({this.storedMenu, this.storedRestaurants = const []});

  FoodMenu? storedMenu;
  List<FoodRestaurant> storedRestaurants;
  int menuWrites = 0;
  int restaurantWrites = 0;

  @override
  FoodMenu? get torslandaMenu => storedMenu;

  @override
  List<FoodRestaurant> get lindholmenRestaurants => storedRestaurants;

  @override
  Future<void> saveTorslandaMenu(FoodMenu menu) async {
    menuWrites++;
    storedMenu = menu;
  }

  @override
  Future<void> saveLindholmenRestaurants(
    List<FoodRestaurant> restaurants,
  ) async {
    restaurantWrites++;
    storedRestaurants = restaurants;
  }

  @override
  Future<void> clear() async {
    storedMenu = null;
    storedRestaurants = const [];
  }
}

FoodMenu _menu(String name) => FoodMenu(
  campus: 0,
  isoWeek: 10,
  isoWeekYear: 2026,
  fetchedAt: DateTime.utc(2026, 3, 2),
  days: [
    FoodMenuDay(
      weekday: 1,
      isToday: false,
      dishes: [FoodDish(title: name, category: 'Dish of the day')],
    ),
  ],
);

List<FoodRestaurant> _restaurants(String name) => [
  FoodRestaurant(
    id: 1,
    name: name,
    latitude: 57.7,
    longitude: 11.9,
    rating: 4.2,
  ),
];

void main() {
  test('a page that fails does not throw away the other page', () async {
    final cache = _FakeCache();
    final cubit = FoodCubit(
      client: _OneFailingClient(failsLindholmen: true),
      cache: cache,
    );
    addTearDown(cubit.close);

    await cubit.refresh();

    // Torslanda parsed, so its menu is kept and cached.
    expect(cubit.state.torslandaMenu, isNotNull);
    expect(cubit.state.torslandaMenu!.days.single.dishes.single.title, 'Soup');
    expect(cache.storedMenu, isNotNull);
    // The failure is still reported.
    expect(cubit.state.error, isNotNull);
  });

  test('the restaurant cache is replaced when only that page parsed', () async {
    // Torslanda failed and Lindholmen parsed, with the same number of
    // restaurants as the stored list. The write used to be skipped whenever
    // the menu had failed and the count had not moved, so a restaurant that
    // was renamed or moved kept its old name and position forever.
    final cache = _FakeCache(storedRestaurants: _restaurants('Old name'));
    final cubit = FoodCubit(
      client: _OneFailingClient(failsTorslanda: true),
      cache: cache,
    );
    addTearDown(cubit.close);

    await cubit.refresh();

    expect(cache.restaurantWrites, 1);
    expect(cache.storedRestaurants.single.name, 'New name');
    expect(cubit.state.lindholmenRestaurants.single.name, 'New name');
  });

  test('the restaurant cache is replaced when the content changes, not only its size', () async {
    final cache = _FakeCache(storedRestaurants: _restaurants('Old name'));
    final cubit = FoodCubit(client: _StubClient(), cache: cache);
    addTearDown(cubit.close);

    await cubit.refresh();

    // Same count, different content: the stale list must not be kept.
    expect(cache.storedRestaurants.single.name, 'New name');
    expect(cubit.state.lindholmenRestaurants.single.name, 'New name');
  });

  test('both pages failing leaves the cache untouched', () async {
    final cache = _FakeCache(
      storedMenu: _menu('Yesterday'),
      storedRestaurants: _restaurants('Old name'),
    );
    final cubit = FoodCubit(
      client: _OneFailingClient(failsBoth: true),
      cache: cache,
    );
    addTearDown(cubit.close);

    await cubit.refresh();

    expect(cache.menuWrites, 0);
    expect(cache.restaurantWrites, 0);
    expect(cache.storedMenu!.days.single.dishes.single.title, 'Yesterday');
    expect(cache.storedRestaurants.single.name, 'Old name');
    expect(cubit.state.error, isNotNull);
  });

  test('both pages succeeding replaces what is stored', () async {
    final cache = _FakeCache(storedMenu: _menu('Yesterday'));
    final cubit = FoodCubit(client: _StubClient(), cache: cache);
    addTearDown(cubit.close);

    await cubit.refresh();

    expect(cache.storedMenu!.days.single.dishes.single.title, 'Soup');
    expect(cache.storedRestaurants.single.name, 'New name');
    expect(cubit.state.error, isNull);
  });
}

final class _StubClient implements FoodClient {
  @override
  Future<FoodMenu> fetchTorslandaMenu({String languageCode = 'sv'}) async =>
      _menu('Soup');

  @override
  Future<List<FoodRestaurant>> fetchLindholmenRestaurants() async =>
      _restaurants('New name');
}

final class _OneFailingClient implements FoodClient {
  _OneFailingClient({
    this.failsLindholmen = false,
    this.failsBoth = false,
    this.failsTorslanda = false,
  });

  final bool failsLindholmen;
  final bool failsBoth;
  final bool failsTorslanda;

  @override
  Future<FoodMenu> fetchTorslandaMenu({String languageCode = 'sv'}) async {
    if (failsBoth || failsTorslanda) {
      throw const FoodException('Torslanda page did not contain a menu.');
    }
    return _menu('Soup');
  }

  @override
  Future<List<FoodRestaurant>> fetchLindholmenRestaurants() async {
    if (failsLindholmen || failsBoth) {
      throw const FoodException('The Lindholmen page could not be read.');
    }
    return _restaurants('New name');
  }
}
