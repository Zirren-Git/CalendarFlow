import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/ui/planner/shell/planner_destination.dart';
import 'package:flow/ui/planner/shell/planner_navigation_shell.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_press.dart';
import 'package:flow/ui/planner/widgets/planner_vibrancy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  group('PlannerPress', () {
    testWidgets('the child scales down on pointer down and back on up', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: PlannerPress(child: const Text('tap me'))),
      );

      final scaleFinder = find.byType(AnimatedScale);
      double scaleOf() =>
          tester.widget<AnimatedScale>(scaleFinder).scale;

      expect(scaleOf(), 1, reason: 'at rest the control is full size');

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('tap me')),
      );
      await tester.pump();
      expect(
        scaleOf(),
        plannerPressScale,
        reason: 'a held pointer scales the control down',
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(scaleOf(), 1, reason: 'releasing springs the control back');
    });
  });

  group('PlannerVibrancy', () {
    testWidgets('the tint paints when the guard disables the blur', (
      tester,
    ) async {
      // The guard is a one-way switch per run, so the test flips it by hand
      // and puts it back afterwards.
      final previous = PlannerVibrancyGuard.enabled.value;
      PlannerVibrancyGuard.enabled.value = false;
      addTearDown(() => PlannerVibrancyGuard.enabled.value = previous);

      await tester.pumpWidget(
        MaterialApp(home: PlannerVibrancy(child: const Text('the bar'))),
      );

      final element = tester.element(find.byType(PlannerVibrancy));
      final colors = plannerColorsOf(element);

      // No blur, but the vibrant tint still paints, so the surface still
      // reads as a separate layer.
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == colors.vibrant,
        ),
        findsWidgets,
        reason: 'the vibrant tint must paint without the blur',
      );
    });

    testWidgets('the blur paints while the guard allows it', (tester) async {
      final previous = PlannerVibrancyGuard.enabled.value;
      PlannerVibrancyGuard.enabled.value = true;
      addTearDown(() => PlannerVibrancyGuard.enabled.value = previous);

      await tester.pumpWidget(
        MaterialApp(home: PlannerVibrancy(child: const Text('the bar'))),
      );

      expect(find.byType(BackdropFilter), findsOneWidget);
    });
  });

  group('PlannerNavigationShell routing', () {
    testWidgets('a narrow bar tap routes through the router', (tester) async {
      // The bar must send the tap to the router, so the test drives a real
      // router and taps a destination the way a finger would. Every known
      // destination gets a route, so no tap can dead-end.
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // Every page carries the shell, so the bar the test taps is the real
      // one and each tap lands on a page that draws the bar again.
      final router = GoRouter(
        routes: [
          for (final destination in PlannerDestinationRegistry.all)
            GoRoute(
              path: destination.path,
              builder: (context, state) => PlannerNavigationShell(
                child: Text('page ${destination.path}'),
              ),
            ),
        ],
      );
      addTearDown(router.dispose);

      late AppLocalizations l10n;
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            l10n = AppLocalizations.of(context);
            return child ?? const SizedBox.shrink();
          },
        ),
      );
      await tester.pumpAndSettle();

      // Tap the second default destination through its label.
      final target = PlannerDestinationRegistry.defaults[1];
      await tester.tap(find.text(target.label(l10n)));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, target.path);
    });
  });
}