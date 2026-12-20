import 'package:flow/ui/planner/quick_add/planner_quick_add.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flow/ui/planner/widgets/planner_inspector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlannerInspectorPanel', () {
    testWidgets('the panel shows the item and closes on request', (tester) async {
      var closed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerInspectorPanel(
              item: const PlannerInspectorItem(
                title: 'Matematik',
                kind: PlannerQuickAddKind.event,
              ),
              onClose: () => closed++,
              closeLabel: 'Done',
            ),
          ),
        ),
      );
      expect(find.text('Matematik'), findsOneWidget);
      await tester.tap(find.byTooltip('Done'));
      expect(closed, 1);
    });

    testWidgets('an empty section says it is empty rather than vanishing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerInspectorPanel(
              item: const PlannerInspectorItem(title: 'Matematik'),
              onClose: _noop,
            ),
          ),
        ),
      );
      expect(find.text('No notes'), findsOneWidget);
      expect(find.text('No subtasks'), findsOneWidget);
      expect(find.text('Does not repeat'), findsOneWidget);
      expect(find.text('This device only'), findsOneWidget);
      expect(find.text('No people linked'), findsOneWidget);
      expect(find.text('No places linked'), findsOneWidget);
    });

    testWidgets('a filled section shows its values', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerInspectorPanel(
              item: PlannerInspectorItem(
                title: 'Prov',
                notes: 'Read chapter four',
                recurrence: 'Every week on Monday',
                subtasks: <PlannerInspectorSubtask>[
                  PlannerInspectorSubtask(title: 'Read'),
                  PlannerInspectorSubtask(title: 'Wrote', done: true),
                ],
                source: PlannerInspectorSource(
                  name: 'School calendar',
                  url: 'https://example.test/dav',
                  lastSync: 'today',
                ),
                places: <String>['Torslanda'],
                people: <String>['Sara'],
              ),
              onClose: _noop,
            ),
          ),
        ),
      );
      expect(find.text('Read chapter four'), findsOneWidget);
      expect(find.text('Every week on Monday'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      expect(find.text('School calendar'), findsOneWidget);
      expect(find.text('https://example.test/dav'), findsOneWidget);
      expect(find.text('Synced today'), findsOneWidget);
      expect(find.text('Torslanda'), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
    });

    testWidgets('a done subtask is struck through', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerInspectorPanel(
              item: PlannerInspectorItem(
                title: 'Prov',
                subtasks: <PlannerInspectorSubtask>[
                  PlannerInspectorSubtask(title: 'Wrote', done: true),
                ],
              ),
              onClose: _noop,
            ),
          ),
        ),
      );
      final text = tester.widget<Text>(find.text('Wrote'));
      expect(text.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('the panel shows the item kind as its icon', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerInspectorPanel(
              item: PlannerInspectorItem(
                title: 'A note',
                kind: PlannerQuickAddKind.note,
                accent: plannerMint,
              ),
              onClose: _noop,
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.sticky_note_2_outlined), findsOneWidget);
    });

    testWidgets('a source with no url draws no url pill', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerInspectorPanel(
              item: PlannerInspectorItem(
                title: 'Prov',
                source: PlannerInspectorSource(name: 'School calendar'),
              ),
              onClose: _noop,
            ),
          ),
        ),
      );
      expect(find.text('School calendar'), findsOneWidget);
      expect(find.text('Synced '), findsNothing);
    });
  });
}

/// A do-nothing callback, used where the test does not care what it does.
void _noop() {}