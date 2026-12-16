import 'package:flow/cubits/food.dart';
import 'package:flow/models/food_menu.dart';
import 'package:flow/pages/food/page.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Draws the Lindholmen restaurant list from a state, without the shell.
///
/// The parsers and the map maths are tested, and the cubit's Lindholmen path is
/// tested. The list itself was not: it sat inside the food page, which sits
/// inside the app shell, and the shell cannot be built under a bare MaterialApp
/// because a settings-driven builder in it hits a null check. So the list is
/// drawn on its own.
FoodState _stateWith(List<FoodRestaurant> restaurants) => FoodState(
  lindholmenRestaurants: restaurants,
);

void main() {
  testWidgets('every restaurant the page parsed is listed', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LindholmenRestaurants(
            state: _stateWith(const [
              FoodRestaurant(
                id: 1,
                name: 'Picadeli Lindholmen',
                latitude: 57.707371002858,
                longitude: 11.943660998691,
                rating: 4.4,
              ),
              FoodRestaurant(
                id: 2,
                name: 'Oscars Lindholmen',
                latitude: 57.7075,
                longitude: 11.9441,
                rating: 0,
              ),
            ]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Picadeli Lindholmen'), findsOneWidget);
    expect(find.text('Oscars Lindholmen'), findsOneWidget);
    // A restaurant with no rating says so rather than showing a zero.
    final element = tester.element(find.byType(LindholmenRestaurants));
    expect(
      find.text(AppLocalizations.of(element).foodUnrated),
      findsOneWidget,
    );
  });

  testWidgets('no restaurants says the canteen published nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LindholmenRestaurants(state: FoodState()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final element = tester.element(find.byType(LindholmenRestaurants));
    expect(
      find.text(AppLocalizations.of(element).foodNoMenu),
      findsOneWidget,
    );
  });
}
