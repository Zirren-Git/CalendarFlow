import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_checkbox.dart';
import 'package:flow/ui/planner/widgets/planner_module_card.dart';
import 'package:flow/ui/planner/widgets/planner_property_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
);

void main() {
  group('PlannerColors', () {
    test('the tokens are read from the theme when it carries them', () {
      final colors = PlannerColors.light();
      expect(colors.canvas, plannerCanvasLight);
      expect(colors.card, plannerCardLight);
      expect(colors.hairline, plannerHairlineLight);
    });

    testWidgets('a missing extension follows the theme brightness', (tester) async {
      late PlannerColors found;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              found = plannerColorsOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      // The default MaterialApp light theme gives the light token set.
      expect(found.canvas, plannerCanvasLight);
      expect(found.card, plannerCardLight);
    });

    testWidgets('a dark theme gives the dark token set', (tester) async {
      late PlannerColors found;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Builder(
            builder: (context) {
              found = plannerColorsOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(found.canvas, plannerCanvasDark);
      expect(found.card, plannerCardDark);
    });

    testWidgets('a registered extension wins over the brightness', (tester) async {
      late PlannerColors found;
      const custom = PlannerColors.light();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light().copyWith(
            extensions: const <ThemeExtension<dynamic>>[custom],
          ),
          home: Builder(
            builder: (context) {
              found = plannerColorsOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(identical(found, custom), isTrue);
    });
    test('the accent list holds every accent once', () {
      final colors = PlannerColors.light();
      expect(colors.accents, hasLength(6));
      expect(colors.accents.toSet(), hasLength(6));
      expect(colors.accents, contains(plannerMint));
      expect(colors.accents, contains(plannerLavender));
    });

    test('a wash lowers the alpha of its accent', () {
      final wash = plannerWash(plannerMint, alpha: 0.2);
      expect(wash.a, closeTo(0.2, 0.001));
      expect(wash.r, plannerMint.r);
    });

    test('lerp blends two token sets', () {
      final blended = PlannerColors.light().lerp(PlannerColors.dark(), 1.0);
      expect(blended.canvas, plannerCanvasDark);
    });
  });

  group('PlannerModuleCard', () {
    testWidgets('the card shows its title and its body', (tester) async {
      await tester.pumpWidget(
        _host(const PlannerModuleCard(title: 'Today', child: Text('a lesson'))),
      );
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('a lesson'), findsOneWidget);
    });

    testWidgets('a collapse hides the body and a tap restores it', (tester) async {
      await tester.pumpWidget(
        _host(
          const PlannerModuleCard(
            title: 'Today',
            collapsible: true,
            child: Text('a lesson'),
          ),
        ),
      );
      expect(find.text('a lesson'), findsOneWidget);

      await tester.tap(find.byTooltip('Collapse'));
      await tester.pumpAndSettle();
      expect(find.text('a lesson'), findsNothing);

      await tester.tap(find.byTooltip('Expand'));
      await tester.pumpAndSettle();
      expect(find.text('a lesson'), findsOneWidget);
    });

    testWidgets('a card with no add button shows no add button', (tester) async {
      await tester.pumpWidget(
        _host(const PlannerModuleCard(title: 'Today', child: Text('a lesson'))),
      );
      expect(find.byTooltip('Add'), findsNothing);
    });

    testWidgets('a card with an add button reports a press', (tester) async {
      var pressed = 0;
      await tester.pumpWidget(
        _host(
          PlannerModuleCard(
            title: 'Today',
            onAdd: () => pressed++,
            child: const Text('a lesson'),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Add'));
      expect(pressed, 1);
    });
  });

  group('PlannerCheckbox', () {
    testWidgets('a checked box reports a toggle to false', (tester) async {
      var value = true;
      await tester.pumpWidget(
        _host(
          PlannerCheckbox(
            value: value,
            onChanged: (next) => value = next,
          ),
        ),
      );
      await tester.tap(find.byType(PlannerCheckbox));
      expect(value, isFalse);
    });

    testWidgets('an unchecked box toggles to true', (tester) async {
      var value = false;
      await tester.pumpWidget(
        _host(
          PlannerCheckbox(
            value: value,
            onChanged: (next) => value = next,
          ),
        ),
      );
      await tester.tap(find.byType(PlannerCheckbox));
      expect(value, isTrue);
    });

    testWidgets('a read-only box takes no tap', (tester) async {
      await tester.pumpWidget(
        _host(const PlannerCheckbox(value: false, onChanged: null)),
      );
      expect(find.byType(PlannerCheckbox), findsOneWidget);
    });
  });

  group('PlannerPropertyPill', () {
    testWidgets('a pill shows its label', (tester) async {
      await tester.pumpWidget(
        _host(const PlannerPropertyPill(label: 'Matematik')),
      );
      expect(find.text('Matematik'), findsOneWidget);
    });

    testWidgets('a pill reports a tap', (tester) async {
      var pressed = 0;
      await tester.pumpWidget(
        _host(
          PlannerPropertyPill(label: 'Matematik', onTap: () => pressed++),
        ),
      );
      await tester.tap(find.text('Matematik'));
      expect(pressed, 1);
    });

    testWidgets('a selected pill draws a heavier border', (tester) async {
      await tester.pumpWidget(
        _host(
          const PlannerPropertyPill(label: 'Matematik', selected: true),
        ),
      );
      final decorated = tester.widget<Container>(
        find.descendant(of: find.byType(PlannerPropertyPill), matching: find.byType(Container)).first,
      );
      final decoration = decorated.decoration as BoxDecoration;
      expect(decoration.border, isNotNull);
    });
  });
}
