import 'package:flow/api/storage/food/cache.dart';
import 'package:flow/api/storage/food/client.dart';
import 'package:flow/cubits/food.dart';
import 'package:flow/helpers/date.dart';
import 'package:flow/models/food_menu.dart';
import 'package:flow/models/map_tiles.dart';
import 'package:flow/models/school_location.dart';
import 'package:flow/widgets/navigation.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// The two campuses the food screen has a tab each for.
const List<SchoolLocation> _foodCampuses = <SchoolLocation>[
  SchoolLocation.torslanda,
  SchoolLocation.lindholmen,
];

/// Opens the food tab.
///
/// The campus the user lands on is the one their timetable puts them at, because
/// the food screen is opened where the user is. A user whose schedule says
/// nothing starts on Torslanda.
class FoodPage extends StatelessWidget {
  const FoodPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider<FoodCubit>(
    create: (context) => FoodCubit(
      client: const HttpFoodClient(),
      cache: FoodCache(context.read<SharedPreferences>()),
    )..loadCached(),
    child: const _FoodView(),
  );
}

class _FoodView extends StatefulWidget {
  const _FoodView();

  @override
  State<_FoodView> createState() => _FoodViewState();
}

class _FoodViewState extends State<_FoodView> {
  @override
  void initState() {
    super.initState();
    // One fetch on open, so a stale cache is caught up with without the user
    // having to press refresh.
    Future.microtask(() {
      if (!mounted) return;
      context.read<FoodCubit>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);

    return BlocBuilder<FoodCubit, FoodState>(
      builder: (context, state) {
        final active = _foodCampuses.contains(state.homeCampus)
            ? _foodCampuses.indexOf(state.homeCampus)
            : 0;
        return FlowNavigation(
          title: localizations.foodTitle,
          actions: [
            IconButton(
              icon: const PhosphorIcon(PhosphorIconsLight.arrowClockwise),
              tooltip: localizations.foodRefresh,
              onPressed: state.loading
                  ? null
                  : () => context.read<FoodCubit>().refresh(),
            ),
          ],
          body: DefaultTabController(
            initialIndex: active,
            length: _foodCampuses.length,
            child: Column(
              children: [
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final campus in _foodCampuses)
                      Tab(text: locationLabel(campus)),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      TorslandaMenu(state: state),
                      LindholmenRestaurants(state: state),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Torslanda's canteen menu for the week, dish of the day only.
class TorslandaMenu extends StatelessWidget {
  const TorslandaMenu({super.key, required this.state});

  final FoodState state;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final menu = state.torslandaMenu;
    final campusRestaurants = state.lindholmenRestaurants
        .where((item) => item.campus == SchoolLocation.torslanda)
        .toList();

    if (menu == null && campusRestaurants.isEmpty) {
      return _FoodMessage(
        icon: state.loading
            ? PhosphorIconsLight.bowlFood
            : PhosphorIconsLight.warningCircle,
        message: state.loading ? null : (state.error ?? localizations.foodNoMenu),
        loading: state.loading,
      );
    }

    final bool? coversThisWeek = menu?.coversWeekOf(DateTime.now());

    return RefreshIndicator(
      onRefresh: () => context.read<FoodCubit>().refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (campusRestaurants.isNotEmpty) ...[
            Text(
              localizations.foodRestaurantCount(campusRestaurants.length),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            for (final restaurant in campusRestaurants)
              _RestaurantTile(
                restaurant: restaurant,
                onTap: () => openWalkingDirections(restaurant),
              ),
            const SizedBox(height: 16),
          ],
          if (menu != null) ...[
          Text(
            localizations.foodMenuFor('${menu.isoWeek}'),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            localizations.foodFetchedAt(
              DateFormat.yMMMEd(locale).add_Hm().format(menu.fetchedAt),
            ),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          // A menu the canteen has not refreshed for the current week is still
          // worth showing, but saying so is what stops a user being surprised
          // by last week's lunch.
          if (coversThisWeek == false) ...[
            const SizedBox(height: 8),
            Text(
              localizations.foodStaleMenu('${menu.isoWeek}'),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final day in menu.days)
            if (day.dishesOfTheDay.isNotEmpty)
              _MenuDayCard(day: day, menu: menu),
          if (menu.days.every((day) => day.dishesOfTheDay.isEmpty))
            _FoodMessage(
              icon: PhosphorIconsLight.bowlFood,
              message: localizations.foodNoDishOfTheDay,
            ),
          ],
        ],
      ),
    );
  }
}

/// One day of the menu, with its dish of the day.
class _MenuDayCard extends StatelessWidget {
  const _MenuDayCard({required this.day, required this.menu});

  final FoodMenuDay day;
  final FoodMenu menu;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final date = menu.monday.add(Duration(days: day.weekday - 1));
    final accent = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: day.isToday
            ? accent.withValues(alpha: 0.14)
            : theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  PhosphorIcon(
                    PhosphorIconsLight.calendarBlank,
                    size: 16,
                    color: day.isToday
                        ? accent
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    DateFormat.EEEE(locale).formatCapitalized(date),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: day.isToday ? accent : null,
                    ),
                  ),
                  const SizedBox(height: 0),
                  const SizedBox(width: 8),
                  Text(
                    DateFormat.MMMd(locale).format(date),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (day.isToday) ...[
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        localizations.today,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              for (final dish in day.dishesOfTheDay) ...[
                Text(dish.title, style: theme.textTheme.titleSmall),
                if (dish.description != null &&
                    dish.description!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    dish.description!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The restaurants around Lindholmen, and the map for the one picked.
class LindholmenRestaurants extends StatefulWidget {
  const LindholmenRestaurants({super.key, required this.state});

  final FoodState state;

  @override
  State<LindholmenRestaurants> createState() =>
      _LindholmenRestaurantsState();
}

class _LindholmenRestaurantsState extends State<LindholmenRestaurants> {
  FoodRestaurant? _selected;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final restaurants = widget.state.lindholmenRestaurants
        .where((item) => item.campus == SchoolLocation.lindholmen)
        .toList();

    if (restaurants.isEmpty) {
      return _FoodMessage(
        icon: PhosphorIconsLight.mapPin,
        message: widget.state.loading
            ? null
            : (widget.state.error ?? localizations.foodNoMenu),
        loading: widget.state.loading,
      );
    }

    final selected = _selected;
    return RefreshIndicator(
      onRefresh: () => context.read<FoodCubit>().refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(
            localizations.foodRestaurantCount(restaurants.length),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (selected != null) ...[
            _RestaurantMap(restaurant: selected),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openWalkingDirections(selected),
              icon: const PhosphorIcon(PhosphorIconsLight.mapTrifold),
              label: Text(localizations.foodWalkingDirections),
            ),
            const SizedBox(height: 16),
          ],
          for (final restaurant in restaurants)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                child: Text(
                  restaurant.name.characters.first.toUpperCase(),
                  style: theme.textTheme.labelLarge,
                ),
              ),
              title: Text(restaurant.name),
              subtitle: Text(
                restaurant.rating > 0
                    ? localizations.foodRating(
                        restaurant.rating.toStringAsFixed(1),
                      )
                    : localizations.foodUnrated,
              ),
              selected: selected?.id == restaurant.id,
              selectedTileColor: theme.colorScheme.surfaceContainer,
              onTap: () => setState(() => _selected = restaurant),
            ),
        ],
      ),
    );
  }

  /// Opens Google Maps' walking directions in the browser or the Maps app.
  ///
  /// Launched rather than embedded, because the Directions API would need an
  /// API key this app does not have and should not embed.
  Future<void> _openWalkingDirections(FoodRestaurant restaurant) async {
    final uri = Uri.parse(restaurant.walkingDirectionsUrl());
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// One restaurant row in the Torslanda list.
class _RestaurantTile extends StatelessWidget {
  const _RestaurantTile({required this.restaurant, this.onTap});

  final FoodRestaurant restaurant;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        child: Text(
          restaurant.name.characters.first.toUpperCase(),
          style: theme.textTheme.labelLarge,
        ),
      ),
      title: Text(restaurant.name),
      subtitle: Text(
        restaurant.rating > 0
            ? localizations.foodRating(
                restaurant.rating.toStringAsFixed(1),
              )
            : localizations.foodUnrated,
      ),
      onTap: onTap,
    );
  }
}

/// Opens Google Maps' walking directions in the browser or the Maps app.
///
/// Launched rather than embedded, because the Directions API would need an
/// API key this app does not have and should not embed.
Future<void> openWalkingDirections(FoodRestaurant restaurant) async {
  final uri = Uri.parse(restaurant.walkingDirectionsUrl());
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// The map of the area around [restaurant], built from OpenStreetMap tiles.
///
/// The tiles are the same free source the school's own restaurant map uses, so
/// the map needs no API key of its own. A marker is drawn at the restaurant and
/// the user pans and zooms the grid themselves.
class _RestaurantMap extends StatelessWidget {
  const _RestaurantMap({required this.restaurant});

  final FoodRestaurant restaurant;

  /// The zoom the map opens at.
  ///
  /// Eighteen, which is street level: close enough to see which side of the
  /// block the restaurant is on, and far enough out to show the way in.
  static const int _zoom = 18;

  /// Number of tiles across and down.
  ///
  /// Three in each direction gives a 768-pixel square, which is a large enough
  /// area to give the surroundings context on a phone.
  static const int _span = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (originX, originY) = tileOrigin(
      restaurant.latitude,
      restaurant.longitude,
      _zoom,
      _span,
    );
    final alignment = markerAlignment(
      restaurant.latitude,
      restaurant.longitude,
      _zoom,
      _span,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 260,
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Stack(
            children: [
              Column(
                children: [
                  for (var row = 0; row < _span; row++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var column = 0; column < _span; column++)
                            Expanded(
                              child: Image.network(
                                tileUrl(_zoom, originX + column, originY + row),
                                fit: BoxFit.cover,
                                // A tile that could not load shows the surface
                                // rather than a broken image icon, because the
                                // map's job is to give the surroundings and one
                                // missing tile does not stop it doing that.
                                errorBuilder: (context, error, stackTrace) =>
                                    ColoredBox(
                                      color: theme.colorScheme.surfaceContainer,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
              // The marker, at the fraction of the grid the restaurant is at.
              Align(
                alignment: Alignment(alignment.x, alignment.y),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhosphorIcon(
                      PhosphorIconsFill.mapPin,
                      color: theme.colorScheme.error,
                      size: 34,
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        restaurant.name,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
/// A line of text, or a spinner, standing in for content that has not arrived.
class _FoodMessage extends StatelessWidget {
  const _FoodMessage({
    required this.icon,
    this.message,
    this.loading = false,
  });

  final IconData icon;
  final String? message;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PhosphorIcon(
            icon,
            size: 32,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            message ?? '',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}