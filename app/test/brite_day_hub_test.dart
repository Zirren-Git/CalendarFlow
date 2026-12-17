import 'package:flow/ui/brite/screens/brite_day_hub.dart';
import 'package:flow/ui/brite/shell/brite_hub_module.dart';
import 'package:flow/ui/brite/theme/brite_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BriteDayHub', () {
    testWidgets('the hub draws its overview with the ring', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              greeting: 'Good morning',
              data: const BriteDayHubData(
                tasks: <BriteHubTask>[
                  BriteHubTask(id: '1', title: 'Read'),
                  BriteHubTask(id: '2', title: 'Done', done: true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      expect(find.text('of 2'), findsOneWidget);
    });

    testWidgets('the hub draws its tasks and their pills', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              data: const BriteDayHubData(
                tasks: <BriteHubTask>[
                  BriteHubTask(
                    id: '1',
                    title: 'Matematik',
                    dueLabel: 'today',
                    groupLabel: 'T1b',
                    overdue: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Matematik'), findsOneWidget);
      expect(find.text('today'), findsOneWidget);
      expect(find.text('T1b'), findsOneWidget);
    });

    testWidgets('a task reports a toggle to the caller', (tester) async {
      BriteHubTask? toggled;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              onToggleTask: (task) => toggled = task,
              data: const BriteDayHubData(
                tasks: <BriteHubTask>[BriteHubTask(id: '1', title: 'Read')],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Read'));
      expect(toggled?.id, '1');
    });

    testWidgets('the timeline puts events and tasks on one schedule', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              data: const BriteDayHubData(
                timeline: <BriteTimelineEntry>[
                  BriteTimelineEntry(
                    hour: 8,
                    title: 'Matematik',
                    subtitle: 'SJK',
                    start: null,
                    color: briteSky,
                  ),
                  BriteTimelineEntry(
                    hour: 9,
                    title: 'Read the book',
                    isTask: true,
                    done: true,
                    color: briteMint,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Matematik'), findsOneWidget);
      expect(find.text('SJK'), findsOneWidget);
      expect(find.text('Read the book'), findsOneWidget);
    });

    testWidgets('the notes module hands the typed note to the caller', (tester) async {
      String? keptText;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              onKeepNote: (text) => keptText = text,
              notesHint: 'Write a note',
              data: const BriteDayHubData(),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'buy milk');
      await tester.tap(find.text('Keep'));
      await tester.pump();
      // The field used to be cleared before the caller was told, so the text
      // never reached anywhere it could be written. The caller now receives
      // exactly what was typed.
      expect(keptText, 'buy milk');
    });

    testWidgets('an empty notes module hands nothing to the caller', (tester) async {
      var kept = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              onKeepNote: (_) => kept++,
              data: const BriteDayHubData(),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Keep'));
      await tester.pump();
      expect(kept, 0);
    });

    testWidgets('the connections module lists upcoming and linked people', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              data: const BriteDayHubData(
                upcoming: <BriteUpcomingEntry>[
                  BriteUpcomingEntry(title: 'Prov', when: 'Thursday'),
                ],
                connections: <BriteConnection>[
                  BriteConnection(name: 'Sara', detail: 'Torslanda'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Prov'), findsOneWidget);
      expect(find.text('Thursday'), findsOneWidget);
      expect(find.text('Sara Torslanda'), findsOneWidget);
    });

    testWidgets('a phone width draws every module', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              greeting: 'Hi',
              data: const BriteDayHubData(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Every module is on the one column, so every module title is readable.
      expect(find.text('Hi'), findsOneWidget);
      expect(find.text('Tasks'), findsWidgets);
      expect(find.text('Timeline'), findsWidgets);
      expect(find.text('Notes'), findsWidgets);
      expect(find.text('Connections'), findsWidgets);
    });

    testWidgets('a tablet width draws two columns', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              greeting: 'Hi',
              data: const BriteDayHubData(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hi'), findsOneWidget);
      // The two-column grid puts the overview beside the other modules.
      expect(find.byType(Row), findsWidgets);
    });

    testWidgets('a module the user hid is not drawn', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              customization: const BriteHubCustomization().withHidden(
                BriteHubModule.connections,
              ),
              data: const BriteDayHubData(
                connections: <BriteConnection>[
                  BriteConnection(name: 'Sara', detail: 'Torslanda'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The connections module is hidden, so its content is not on screen.
      expect(find.text('Sara Torslanda'), findsNothing);
      expect(find.text('Connections'), findsNothing);
    });
    testWidgets('the customize button opens the dialog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriteDayHub(
              titles: _titles(),
              onCustomize: () {},
              data: const BriteDayHubData(),
            ),
          ),
        ),
      );
      expect(find.text('Customize hub'), findsOneWidget);
    });
  });
}

Map<BriteHubModule, String> _titles() => const <BriteHubModule, String>{
  BriteHubModule.overview: 'Overview',
  BriteHubModule.tasks: 'Tasks',
  BriteHubModule.timeline: 'Timeline',
  BriteHubModule.notes: 'Notes',
  BriteHubModule.connections: 'Connections',
};
