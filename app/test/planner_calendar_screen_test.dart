import 'package:flow/ui/planner/screens/planner_calendar_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 16);
  final week = <DateTime>[
    DateTime(2026, 12, 14),
    DateTime(2026, 12, 15),
    DateTime(2026, 12, 16),
  ];

  group('PlannerScheduleTask', () {
    test('a task with no start is unscheduled', () {
      const task = PlannerScheduleTask(id: '1', title: 'Read');
      expect(task.isUnscheduled, isTrue);
    });

    test('a task with a start is scheduled', () {
      final task = PlannerScheduleTask(
        id: '1',
        title: 'Read',
        start: DateTime(2026, 12, 16, 8),
      );
      expect(task.isUnscheduled, isFalse);
    });
  });

  group('PlannerScheduleAssignment', () {
    test('the assignment carries the task and its slot', () {
      const task = PlannerScheduleTask(id: '1', title: 'Read');
      final assignment = PlannerScheduleAssignment(
        task,
        DateTime(2026, 12, 16, 8),
      );
      expect(assignment.task.id, '1');
      expect(assignment.slot, DateTime(2026, 12, 16, 8));
    });
  });

  group('PlannerCalendarScreen', () {
    testWidgets('the screen draws the drawer and the timeline', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerCalendarScreen(
              day: day,
              weekDays: week,
              tasks: const <PlannerScheduleTask>[
                PlannerScheduleTask(id: '1', title: 'Read the book'),
              ],
              blocks: <PlannerScheduleBlock>[
                PlannerScheduleBlock(
                  id: 'b1',
                  title: 'Matematik',
                  start: DateTime(2026, 12, 16, 8),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The unscheduled task is in the drawer.
      expect(find.text('Read the book'), findsOneWidget);
      // The hour rows of the timeline are on screen.
      expect(find.text('06:00'), findsOneWidget);
      // The scheduled block is on its hour.
      expect(find.text('Matematik'), findsOneWidget);
    });

    testWidgets('an empty drawer says so', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerCalendarScreen(
              day: day,
              emptyTasksLabel: 'Nothing to schedule',
            ),
          ),
        ),
      );
      expect(find.text('Nothing to schedule'), findsOneWidget);
    });

    testWidgets('a week strip picks another day', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerCalendarScreen(
              day: day,
              weekDays: week,
              blocks: <PlannerScheduleBlock>[
                PlannerScheduleBlock(
                  id: 'b1',
                  title: 'Matematik',
                  start: DateTime(2026, 12, 16, 8),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // A day the user picks shows nothing, because the blocks belong to the
      // day the caller named.
      await tester.tap(find.text('Mon 14'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing scheduled'), findsOneWidget);
    });

    testWidgets('dropping a task on an hour reports it to the caller', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      PlannerScheduleAssignment? assigned;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerCalendarScreen(
              day: day,
              tasks: const <PlannerScheduleTask>[
                PlannerScheduleTask(id: '1', title: 'Read the book'),
              ],
              blocks: <PlannerScheduleBlock>[
                PlannerScheduleBlock(
                  id: 'b1',
                  title: 'Matematik',
                  start: DateTime(2026, 12, 16, 8),
                ),
              ],
              onAssignTask: (value) => assigned = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Read the book')),
      );
      await gesture.moveTo(tester.getCenter(find.text('13:00')));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(assigned, isNotNull);
      expect(assigned!.task.id, '1');
      expect(assigned!.slot, DateTime(2026, 12, 16, 13));
    });

    testWidgets('dragging a scheduled block to another hour reports a move', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      PlannerScheduleMove? moved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerCalendarScreen(
              day: day,
              blocks: <PlannerScheduleBlock>[
                PlannerScheduleBlock(
                  id: 'b1',
                  title: 'Matematik',
                  start: DateTime(2026, 12, 16, 8),
                ),
              ],
              onMoveBlock: (value) => moved = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Matematik')),
      );
      await gesture.moveTo(tester.getCenter(find.text('13:00')));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(moved, isNotNull);
      expect(moved!.block.id, 'b1');
      expect(moved!.from, DateTime(2026, 12, 16, 8));
      expect(moved!.to, DateTime(2026, 12, 16, 13));
    });

    testWidgets('a block is not draggable when no move handler is given', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerCalendarScreen(
              day: day,
              blocks: <PlannerScheduleBlock>[
                PlannerScheduleBlock(
                  id: 'b1',
                  title: 'Matematik',
                  start: DateTime(2026, 12, 16, 8),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // A read-only calendar draws the block but offers no drag feedback.
      expect(find.text('Matematik'), findsOneWidget);
      expect(find.byType(Draggable<PlannerScheduleBlock>), findsNothing);
    });    testWidgets('a phone width stacks the timeline above the drawer', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlannerCalendarScreen(
              day: day,
              tasks: const <PlannerScheduleTask>[
                PlannerScheduleTask(id: '1', title: 'Read the book'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Read the book'), findsOneWidget);
    });
  });
}