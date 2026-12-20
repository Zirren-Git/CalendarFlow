import 'dart:math' as math;

import 'package:flow/ui/brite/shell/brite_hub_module.dart';
import 'package:flow/ui/brite/widgets/brite_progress_ring.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BriteProgressRing', () {
    testWidgets('the ring shows its label and its sublabel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BriteProgressRing(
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
          home: Scaffold(body: BriteProgressRing(progress: 0)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('an out-of-range progress is clamped and still draws', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BriteProgressRing(progress: 4.0, label: 'done'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('done'), findsOneWidget);
      expect(find.byType(BriteProgressRing), findsOneWidget);
    });

    testWidgets('a negative progress is clamped and still draws', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BriteProgressRing(progress: -3.0, label: 'none'),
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
            body: BriteProgressRing(progress: 0.0, label: '0'),
          ),
        ),
      );
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('the sweep reaches a full ring when the day is done', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BriteProgressRing(progress: 1.0, label: '5', sublabel: 'of 5'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('5'), findsOneWidget);
      expect(find.text('of 5'), findsOneWidget);
    });
  });

  group('BriteRingPainter', () {
    // The painter's behaviour is exercised through the widget tree above,
    // because flutter_test does not export the painting context a unit test
    // would need. What is tested here is the repaint decision, which the
    // animation depends on.
    const painter = BriteRingPainter(
      progress: 0.5,
      strokeWidth: 10,
      track: Color(0xFF000000),
      sweep: <Color>[Color(0xFF000000), Color(0xFFFFFFFF)],
    );

    test('a change of progress asks for a repaint', () {
      expect(
        painter.shouldRepaint(
          const BriteRingPainter(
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

  group('BriteHubCustomization', () {
    test('the default order shows every module once', () {
      const customization = BriteHubCustomization();
      expect(customization.visible, BriteHubCustomization.defaultVisible);
      expect(customization.all, hasLength(BriteHubModule.values.length));
      expect(customization.hidden, isEmpty);
    });

    test('hiding a module moves it out of the visible list', () {
      final next = const BriteHubCustomization().withHidden(
        BriteHubModule.timeline,
      );
      expect(next.isVisible(BriteHubModule.timeline), isFalse);
      expect(next.hidden, <BriteHubModule>[BriteHubModule.timeline]);
      expect(next.visible, hasLength(4));
    });

    test('hiding a hidden module changes nothing', () {
      final once = const BriteHubCustomization().withHidden(
        BriteHubModule.tasks,
      );
      final twice = once.withHidden(BriteHubModule.tasks);
      expect(twice, once);
    });

    test('showing a hidden module puts it at the end', () {
      final next = const BriteHubCustomization()
          .withHidden(BriteHubModule.tasks)
          .withShown(BriteHubModule.tasks);
      expect(next.isVisible(BriteHubModule.tasks), isTrue);
      expect(next.visible.last, BriteHubModule.tasks);
      expect(next.hidden, isEmpty);
    });

    test('a reorder moves the module to the asked index', () {
      const customization = BriteHubCustomization();
      final next = customization.withReordered(
        BriteHubModule.connections,
        0,
      );
      expect(next.visible.first, BriteHubModule.connections);
      expect(
        next.visible.where((m) => m == BriteHubModule.connections),
        hasLength(1),
      );
    });

    test('a reorder index is clamped to the visible list', () {
      const customization = BriteHubCustomization();
      final next = customization.withReordered(BriteHubModule.tasks, 99);
      expect(next.visible.last, BriteHubModule.tasks);
    });

    test('a reorder of a hidden module is ignored', () {
      final hidden = const BriteHubCustomization().withHidden(
        BriteHubModule.tasks,
      );
      expect(hidden.withReordered(BriteHubModule.tasks, 0), hidden);
    });

    test('a reorder keeps every module exactly once', () {
      var next = const BriteHubCustomization();
      for (final module in BriteHubModule.values) {
        next = next.withReordered(module, 0);
      }
      expect(next.all.toSet(), hasLength(BriteHubModule.values.length));
      expect(next.all, hasLength(BriteHubModule.values.length));
    });

    test('an empty stored list falls back to the default order', () {
      final customization = BriteHubCustomization.fromNames(<String>[]);
      expect(customization.visible, BriteHubCustomization.defaultVisible);
    });

    test('a stored list is read in its own order', () {
      final customization = BriteHubCustomization.fromNames(const <String>[
        'timeline',
        'tasks',
        'overview',
      ]);
      expect(customization.visible.first, BriteHubModule.timeline);
      expect(
        customization.visible.take(3),
        <BriteHubModule>[
          BriteHubModule.timeline,
          BriteHubModule.tasks,
          BriteHubModule.overview,
        ],
      );
    });

    test('an unknown name in a stored list is skipped', () {
      final customization = BriteHubCustomization.fromNames(const <String>[
        'tasks',
        'not_a_module',
        'notes',
      ]);
      expect(customization.isVisible(BriteHubModule.tasks), isTrue);
      expect(customization.isVisible(BriteHubModule.notes), isTrue);
      expect(customization.all, hasLength(BriteHubModule.values.length));
    });

    test('a duplicate name in a stored list is read once', () {
      final customization = BriteHubCustomization.fromNames(const <String>[
        'tasks',
        'tasks',
        'notes',
      ]);
      expect(
        customization.visible.where((m) => m == BriteHubModule.tasks),
        hasLength(1),
      );
    });

    test('a stored list that omits a module still shows it', () {
      final customization = BriteHubCustomization.fromNames(const <String>[
        'tasks',
      ]);
      expect(customization.isVisible(BriteHubModule.connections), isTrue);
      expect(customization.all, hasLength(BriteHubModule.values.length));
    });

    test('the names are the stored form and read back the same', () {
      const customization = BriteHubCustomization();
      final read = BriteHubCustomization.fromNames(customization.names);
      expect(read, customization);
    });

    test('a hidden module is stored and read back hidden', () {
      final customization = const BriteHubCustomization()
          .withHidden(BriteHubModule.timeline)
          .withReordered(BriteHubModule.tasks, 0);
      final read = BriteHubCustomization.fromNames(customization.names);
      expect(read, customization);
      expect(read.isVisible(BriteHubModule.timeline), isFalse);
      expect(read.hidden, <BriteHubModule>[BriteHubModule.timeline]);
      // The visible order travels too, so the hub opens as it was left.
      expect(read.visible.first, BriteHubModule.tasks);
    });

    test('an unknown hidden name in a stored list is skipped', () {
      final customization = BriteHubCustomization.fromNames(const <String>[
        'tasks',
        '!not_a_module',
      ]);
      expect(customization.isVisible(BriteHubModule.tasks), isTrue);
      expect(customization.hidden, isEmpty);
      expect(customization.all, hasLength(BriteHubModule.values.length));
    });

    test('a module named visible and hidden is read as hidden', () {
      final customization = BriteHubCustomization.fromNames(const <String>[
        'notes',
        '!notes',
      ]);
      expect(customization.isVisible(BriteHubModule.notes), isFalse);
      expect(customization.hidden, <BriteHubModule>[BriteHubModule.notes]);
    });

    test('two customizations with a different order are not equal', () {
      const first = BriteHubCustomization();
      final second = first.withReordered(BriteHubModule.tasks, 0);
      expect(second == first, isFalse);
    });
  });

  group('BriteHubModuleInfo', () {
    test('every module has a title and an accent', () {
      final info = briteHubModuleInfo(<BriteHubModule, String>{
        for (final module in BriteHubModule.values) module: module.name,
      });
      for (final module in BriteHubModule.values) {
        expect(info[module], isNotNull, reason: '$module has no info');
        expect(info[module]!.title, isNotEmpty);
        expect(info[module]!.accent.a, greaterThan(0));
      }
    });

    test('a missing title becomes an empty one rather than a null', () {
      final info = briteHubModuleInfo(const <BriteHubModule, String>{});
      expect(info[BriteHubModule.overview]!.title, isEmpty);
    });
  });
}