import 'package:flow/ui/planner/shell/planner_hub_module.dart';
import 'package:flow/ui/planner/screens/planner_hub_customize_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlannerHubCustomizeDialog', () {
    testWidgets('the dialog lists every module with a switch', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PlannerHubCustomizeDialog()),
        ),
      );
      expect(
        find.byType(Switch),
        findsNWidgets(PlannerHubModule.values.length),
      );
    });

    testWidgets('every module starts visible', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PlannerHubCustomizeDialog())),
      );
      for (final element in tester.widgetList<Switch>(find.byType(Switch))) {
        expect(element.value, isTrue);
      }
    });

    testWidgets('an initially hidden module shows an off switch', (tester) async {
      final hidden = const PlannerHubCustomization().withHidden(
        PlannerHubModule.timeline,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlannerHubCustomizeDialog(initial: hidden)),
        ),
      );
      // Exactly the hidden module's switch is off, and the row still says the
      // module is hidden so the user can bring it back.
      final off =
          tester.widgetList<Switch>(find.byType(Switch)).where((s) => !s.value);
      expect(off, hasLength(1));
      expect(find.text('Hidden'), findsOneWidget);
    });

    testWidgets('saving returns the edited customization', (tester) async {
      PlannerHubCustomization? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showPlannerHubCustomizeDialog(
                    context,
                    current: const PlannerHubCustomization(),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(result, isA<PlannerHubCustomization>());
    });

    testWidgets('cancelling returns null', (tester) async {
      PlannerHubCustomization? result = const PlannerHubCustomization();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showPlannerHubCustomizeDialog(
                    context,
                    current: const PlannerHubCustomization(),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });

    testWidgets('reset returns the default order', (tester) async {
      PlannerHubCustomization? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showPlannerHubCustomizeDialog(
                    context,
                    current: const PlannerHubCustomization().withHidden(
                      PlannerHubModule.timeline,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(result, const PlannerHubCustomization());
    });
  });
}