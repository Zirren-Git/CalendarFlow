import 'package:flow/ui/planner/quick_add/planner_quick_add.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlannerQuickAddDraft', () {
    test('a blank title makes the draft invalid', () {
      const draft = PlannerQuickAddDraft(
        title: '   ',
        kind: PlannerQuickAddKind.task,
      );
      expect(draft.isValid, isFalse);
    });

    test('a title with text makes the draft valid', () {
      const draft = PlannerQuickAddDraft(
        title: 'Read the book',
        kind: PlannerQuickAddKind.note,
      );
      expect(draft.isValid, isTrue);
      expect(draft.kind, PlannerQuickAddKind.note);
    });

    test('the draft keeps every property the user picked', () {
      final date = DateTime(2026, 12, 16);
      final draft = PlannerQuickAddDraft(
        title: 'Matematik',
        kind: PlannerQuickAddKind.task,
        date: date,
        notes: 'chapter four',
        group: const PlannerQuickAddOption(id: 'g1', label: 'T1b'),
        place: const PlannerQuickAddOption(id: 'p1', label: 'Torslanda'),
        person: const PlannerQuickAddOption(id: 'u1', label: 'Sara'),
      );
      expect(draft.date, date);
      expect(draft.group?.id, 'g1');
      expect(draft.place?.label, 'Torslanda');
      expect(draft.person?.id, 'u1');
      expect(draft.notes, 'chapter four');
    });
  });

  group('PlannerQuickAddSheet', () {
    Widget host({ValueChanged<PlannerQuickAddDraft>? onSubmit}) => MaterialApp(
      home: Scaffold(
        body: PlannerQuickAddSheet(
          onSubmit: onSubmit,
          groups: const [
            PlannerQuickAddOption(id: 'g1', label: 'T1b'),
            PlannerQuickAddOption(id: 'g2', label: 'Soder'),
          ],
          places: const [
            PlannerQuickAddOption(id: 'p1', label: 'Torslanda'),
          ],
          people: const [
            PlannerQuickAddOption(id: 'u1', label: 'Sara'),
          ],
        ),
      ),
    );

    testWidgets('the sheet opens with a title field and three types', (tester) async {
      await tester.pumpWidget(host());
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('Task'), findsOneWidget);
      expect(find.text('Event'), findsOneWidget);
      expect(find.text('Note'), findsOneWidget);
    });

    testWidgets('a typed title is offered as a task by default', (tester) async {
      PlannerQuickAddDraft? submitted;
      await tester.pumpWidget(
        host(onSubmit: (draft) => submitted = draft),
      );
      await tester.enterText(find.byType(TextField).first, 'Read the book');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(submitted, isNotNull);
      expect(submitted!.kind, PlannerQuickAddKind.task);
      expect(submitted!.title, 'Read the book');
    });

    testWidgets('a blank title writes nothing', (tester) async {
      var submitted = 0;
      await tester.pumpWidget(host(onSubmit: (_) => submitted++));
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(submitted, 0);
    });

    testWidgets('the type toggle changes the kind', (tester) async {
      PlannerQuickAddDraft? submitted;
      await tester.pumpWidget(
        host(onSubmit: (draft) => submitted = draft),
      );
      await tester.enterText(find.byType(TextField).first, 'Buy milk');
      await tester.tap(find.text('Note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(submitted!.kind, PlannerQuickAddKind.note);
    });

    testWidgets('the group, place and person pills appear when offered', (tester) async {
      await tester.pumpWidget(host());
      expect(find.text('Group'), findsOneWidget);
      expect(find.text('Place'), findsOneWidget);
      expect(find.text('Person'), findsOneWidget);
    });

    testWidgets('a group pill opens a chooser and keeps the answer', (tester) async {
      PlannerQuickAddDraft? submitted;
      await tester.pumpWidget(
        host(onSubmit: (draft) => submitted = draft),
      );
      await tester.enterText(find.byType(TextField).first, 'Study');
      await tester.tap(find.text('Group'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('T1b'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(submitted!.group?.label, 'T1b');
    });

    testWidgets('a sheet with no options shows no group pill', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PlannerQuickAddSheet())),
      );
      expect(find.text('Group'), findsNothing);
      expect(find.text('Place'), findsNothing);
      expect(find.text('Person'), findsNothing);
    });
  });
}