import 'package:flow/cubits/food.dart';
import 'package:flow/models/food_menu.dart';
import 'package:flow/models/school_location.dart';
import 'package:flow/pages/food/page.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Draws the Torslanda menu from a state, without the shell around it.
///
/// The food page lives inside the app shell, and the shell cannot be built under
/// a bare MaterialApp: a settings-driven builder in it hits a null check that
/// FlowApp's own wiring prevents. So the menu is exercised on its own, which is
/// the part that decides whether a student can read what lunch is.
FoodMenu _menu({required int isoWeek, required int isoWeekYear}) => FoodMenu(
  campus: 0,
  isoWeek: isoWeek,
  isoWeekYear: isoWeekYear,
  fetchedAt: DateTime.utc(isoWeekYear, 3, 18, 9),
  days: [
    FoodMenuDay(
      weekday: DateTime.now().weekday,
      isToday: true,
      dishes: [FoodDish(title: 'Kottbullar', category: 'Dish of the day')],
    ),
  ],
);

void main() {
  testWidgets('the dish of the day from a parsed menu is on screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TorslandaMenu(
            state: FoodState(
              torslandaMenu: _menu(isoWeek: 12, isoWeekYear: 2026),
              homeCampus: SchoolLocation.torslanda,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kottbullar'), findsOneWidget);
  });

  testWidgets('a week that is not this week says so', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TorslandaMenu(
            state: FoodState(
              // Far enough back that it cannot be the current week.
              torslandaMenu: _menu(isoWeek: 1, isoWeekYear: 2020),
              homeCampus: SchoolLocation.torslanda,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The message carries the week number in a placeholder, so the sentence is
    // compared whole rather than searched for.
    final element = tester.element(find.byType(TorslandaMenu));
    final template = AppLocalizations.of(element).foodStaleMenu('1');
    expect(find.text(template), findsOneWidget);
  });
}
