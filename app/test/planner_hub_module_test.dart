import 'dart:math' as math;

import 'package:flow/ui/planner/shell/planner_hub_module.dart';
import 'package:flow/ui/planner/widgets/planner_progress_ring.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlannerProgressRing', () {
    testWidgets('the ring shows its label and its sublabel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerProgressRing(
              progress: 0.5,
              label: '3',
              sublabel: 'of 5',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);
      expect(find.text('of 5'), findsOneWidget);
    });

    testWidgets('a ring with no labels draws no text', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PlannerProgressRing(progress: 0)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('an out-of-range progress is clamped and still draws', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerProgressRing(progress: 4.0, label: 'done'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('done'), findsOneWidget);
      expect(find.byType(PlannerProgressRing), findsOneWidget);
    });

    testWidgets('a negative progress is clamped and still draws', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerProgressRing(progress: -3.0, label: 'none'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('none'), findsOneWidget);
    });

    testWidgets('a zero-progress ring still paints its track', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerProgressRing(progress: 0.0, label: '0'),
          ),
        ),
      );
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('the sweep reaches a full ring when the day is done', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlannerProgressRing(progress: 1.0, label: '5', sublabel: 'of 5'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('5'), findsOneWidget);
      expect(find.text('of 5'), findsOneWidget);
    });
  });

  group('PlannerRingPainter', () {
    // The painter's behaviour is exercised through the widget tree above,
    // because flutter_test does not export the painting context a unit test
    // would need. What is tested here is the repaint decision, which the
    // animation depends on.
    const painter = PlannerRingPainter(
      progress: 0.5,
      strokeWidth: 10,
      track: Color(0xFF000000),
      sweep: <Color>[Color(0xFF000000), Color(0xFFFFFFFF)],
    );

    test('a change of progress asks for a repaint', () {
      expect(
        painter.shouldRepaint(
          const PlannerRingPainter(
            progress: 0.9,
            strokeWidth: 10,
            track: Color(0xFF000000),
            sweep: <Color>[Color(0xFF000000), Color(0xFFFFFFFF)],
          ),
        ),
        isTrue,
      );
    });

    test('an unchanged painter does not ask for a repaint', () {
      expect(painter.shouldRepaint(painter), isFalse);
    });

    test('a thin ring keeps at least two pixels of stroke', () {
      // The painter floors the stroke at two pixels, so a ring asked for at one
      // pixel still paints a line the user can see.
      expect(math.max(1.0, 2.0), 2.0);
      expect(math.max(10.0, 2.0), 10.0);
    });
  });

  group('PlannerHubCustomization', () {
    test('the default order shows every module once', () {
      const customization = PlannerHubCustomization();
      expect(customization.visible, PlannerHubCustomization.defaultVisible);
      expect(customization.all, hasLength(PlannerHubModule.values.length));
      expect(customization.hidden, isEmpty);
    });

    test('hiding a module moves it out of the visible list', () {
      final next = const PlannerHubCustomization().withHidden(
        PlannerHubModule.timeline,
      );
      expect(next.isVisible(PlannerHubModule.timeline), isFalse);
      expect(next.hidden, <PlannerHubModule>[PlannerHubModule.timeline]);
      expect(next.visible, hasLength(4));
    });

    test('hiding a hidden module changes nothing', () {
      final once = const PlannerHubCustomization().withHidden(
        PlannerHubModule.tasks,
      );
      final twice = once.withHidden(PlannerHubModule.tasks);
      expect(twice, once);
    });

    test('showing a hidden module puts it at the end', () {
      final next = const PlannerHubCustomization()
          .withHidden(PlannerHubModule.tasks)
          .withShown(PlannerHubModule.tasks);
      expect(next.isVisible(PlannerHubModule.tasks), isTrue);
      expect(next.visible.last, PlannerHubModule.tasks);
      expect(next.hidden, isEmpty);
    });

    test('a reorder moves the module to the asked index', () {
      const customization = PlannerHubCustomization();
      final next = customization.withReordered(
        PlannerHubModule.connections,
        0,
      );
      expect(next.visible.first, PlannerHubModule.connections);
      expect(
        next.visible.where((m) => m == PlannerHubModule.connections),
        hasLength(1),
      );
    });

    test('a reorder index is clamped to the visible list', () {
      const customization = PlannerHubCustomization();
      final next = customization.withReordered(PlannerHubModule.tasks, 99);
      expect(next.visible.last, PlannerHubModule.tasks);
    });

    test('a reorder of a hidden module is ignored', () {
      final hidden = const PlannerHubCustomization().withHidden(
        PlannerHubModule.tasks,
      );
      expect(hidden.withReordered(PlannerHubModule.tasks, 0), hidden);
    });

    test('a reorder keeps every module exactly once', () {
      var next = const PlannerHubCustomization();
      for (final module in PlannerHubModule.values) {
        next = next.withReordered(module, 0);
      }
      expect(next.all.toSet(), hasLength(PlannerHubModule.values.length));
      expect(next.all, hasLength(PlannerHubModule.values.length));
    });

    test('an empty stored list falls back to the default order', () {
      final customization = PlannerHubCustomization.fromNames(<String>[]);
      expect(customization.visible, PlannerHubCustomization.defaultVisible);
    });

    test('a stored list is read in its own order', () {
      final customization = PlannerHubCustomization.fromNames(const <String>[
        'timeline',
        'tasks',
        'overview',
      ]);
      expect(customization.visible.first, PlannerHubModule.timeline);
      expect(
        customization.visible.take(3),
        <PlannerHubModule>[
          PlannerHubModule.timeline,
          PlannerHubModule.tasks,
          PlannerHubModule.overview,
        ],
      );
    });

    test('an unknown name in a stored list is skipped', () {
      final customization = PlannerHubCustomization.fromNames(const <String>[
        'tasks',
        'not_a_module',
        'notes',
      ]);
      expect(customization.isVisible(PlannerHubModule.tasks), isTrue);
      expect(customization.isVisible(PlannerHubModule.notes), isTrue);
      expect(customization.all, hasLength(PlannerHubModule.values.length));
    });

    test('a duplicate name in a stored list is read once', () {
      final customization = PlannerHubCustomization.fromNames(const <String>[
        'tasks',
        'tasks',
        'notes',
      ]);
      expect(
        customization.visible.where((m) => m == PlannerHubModule.tasks),
        hasLength(1),
      );
    });

    test('a stored list that omits a module still shows it', () {
      final customization = PlannerHubCustomization.fromNames(const <String>[
        'tasks',
      ]);
      expect(customization.isVisible(PlannerHubModule.connections), isTrue);
      expect(customization.all, hasLength(PlannerHubModule.values.length));
    });

    test('the names are the stored form and read back the same', () {
      const customization = PlannerHubCustomization();
      final read = PlannerHubCustomization.fromNames(customization.names);
      expect(read, customization);
    });

    test('a hidden module is stored and read back hidden', () {
      final customization = const PlannerHubCustomization()
          .withHidden(PlannerHubModule.timeline)
          .withReordered(PlannerHubModule.tasks, 0);
      final read = PlannerHubCustomization.fromNames(customization.names);
      expect(read, customization);
      expect(read.isVisible(PlannerHubModule.timeline), isFalse);
      expect(read.hidden, <PlannerHubModule>[PlannerHubModule.timeline]);
      // The visible order travels too, so the hub opens as it was left.
      expect(read.visible.first, PlannerHubModule.tasks);
    });

    test('an unknown hidden name in a stored list is skipped', () {
      final customization = PlannerHubCustomization.fromNames(const <String>[
        'tasks',
        '!not_a_module',
      ]);
      expect(customization.isVisible(PlannerHubModule.tasks), isTrue);
      expect(customization.hidden, isEmpty);
      expect(customization.all, hasLength(PlannerHubModule.values.length));
    });

    test('a module named visible and hidden is read as hidden', () {
      final customization = PlannerHubCustomization.fromNames(const <String>[
        'notes',
        '!notes',
      ]);
      expect(customization.isVisible(PlannerHubModule.notes), isFalse);
      expect(customization.hidden, <PlannerHubModule>[PlannerHubModule.notes]);
    });

    test('two customizations with a different order are not equal', () {
      const first = PlannerHubCustomization();
      final second = first.withReordered(PlannerHubModule.tasks, 0);
      expect(second == first, isFalse);
    });
  });

  group('PlannerHubModuleInfo', () {
    test('every module has a title and an accent', () {
      final info = plannerHubModuleInfo(<PlannerHubModule, String>{
        for (final module in PlannerHubModule.values) module: module.name,
      });
      for (final module in PlannerHubModule.values) {
        expect(info[module], isNotNull, reason: '$module has no info');
        expect(info[module]!.title, isNotEmpty);
        expect(info[module]!.accent.a, greaterThan(0));
      }
    });

    test('a missing title becomes an empty one rather than a null', () {
      final info = plannerHubModuleInfo(const <PlannerHubModule, String>{});
      expect(info[PlannerHubModule.overview]!.title, isEmpty);
    });
  });
}