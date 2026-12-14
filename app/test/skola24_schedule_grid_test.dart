import 'dart:math' as math;

import 'package:flow/api/storage/skola24/service.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/helpers/color.dart';
import 'package:flow/pages/skola24/schedule_grid.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The block the grid drew around a lesson, found under its label.
Finder _blockOf(Finder label) =>
    find.ancestor(of: label, matching: find.byType(Material)).first;

/// Width of the time axis beside the grid, used as a scale for how wide a full
/// day column is.
const _timeAxisWidth = 52.0;

/// A Monday morning through to Wednesday afternoon, so the grid has lessons on
/// more than one day and more than one hour.
Skola24ScheduleLesson _lesson(
  String guid,
  String name,
  int weekday,
  int startHour,
  int startMinute,
  int endHour,
  int endMinute, {
  String? color,
}) => Skola24ScheduleLesson(
  lessonGuid: guid,
  upstreamId: '$guid@2026-11-2$weekday',
  name: name,
  description: '',
  location: 'T13',
  start: DateTime(2026, 11, 22 + weekday, startHour, startMinute),
  end: DateTime(2026, 11, 22 + weekday, endHour, endMinute),
  color: color,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the grid places each lesson in its day at its hour', (
    tester,
  ) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 10, 11, 30, color: '#0000FF'),
      _lesson('b', 'Programmering 1', 1, 13, 0, 15, 50),
      _lesson('c', 'Fysik 2', 3, 9, 0, 11, 0, color: '#A875DB'),
    ];

    await tester.pumpWidget(await _grid(lessons: lessons, weekStart: monday));
    await tester.pumpAndSettle();

    // Both lessons of Monday and the one of Wednesday are on screen.
    expect(find.text('Matematik 5'), findsOne);
    expect(find.text('Programmering 1'), findsOne);
    expect(find.text('Fysik 2'), findsOne);

    // A lesson is placed at its hour, so the block for 08:10 starts higher on
    // screen than the block for 13:00.
    final early = tester.getTopLeft(find.text('Matematik 5')).dy;
    final late = tester.getTopLeft(find.text('Programmering 1')).dy;
    expect(early, lessThan(late));

    // The subject colour is used, not the themed fallback. It is the *fitted*
// colour: the school publishes #0000FF for a pale background, and on the dark
    // surface the raw block is neon, so the hue is kept and the loudness is
    // brought into a band.
    final background = tester.widget<Material>(
      find
          .ancestor(
            of: find.text('Matematik 5'),
            matching: find.byType(Material),
          )
          .first,
    );
    final expected = fitSurfaceColor(
      const Color(0xff0000ff),
      ThemeData(brightness: Brightness.light).brightness,
    );
    expect(background.color, expected);
    // And the text on it is chosen from the block, not from the theme.
    final label = tester.widget<Text>(find.text('Matematik 5'));
    expect(label.style?.color, onColorFor(expected));

    // Wednesday's lesson sits in a different column from Monday's.
    final wednesday = tester.getTopLeft(find.text('Fysik 2')).dx;
    final mondayLesson = tester.getTopLeft(find.text('Matematik 5')).dx;
    expect(wednesday, greaterThan(mondayLesson));
  });

  testWidgets('a single-colour setting falls back to the theme', (
    tester,
  ) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 10, 11, 30, color: '#0000FF'),
    ];

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        useScheduleColors: false,
      ),
    );
    await tester.pumpAndSettle();

    final background = tester.widget<Material>(
      find
          .ancestor(
            of: find.text('Matematik 5'),
            matching: find.byType(Material),
          )
          .first,
    );
    // Not the subject's blue.
    expect(background.color, isNot(const Color(0xff0000ff)));
  });

  testWidgets(
    'week navigation is offered only when there is a week to move to',
    (tester) async {
      final monday = DateTime(2026, 11, 23);
      final lessons = <Skola24ScheduleLesson>[
        _lesson('a', 'Matematik 5', 1, 8, 10, 11, 30),
      ];

      await tester.pumpWidget(
        await _grid(
          lessons: lessons,
          weekStart: monday,
          hasPrevious: false,
          hasNext: false,
        ),
      );
      await tester.pumpAndSettle();

      final previous = find.widgetWithIcon(
        IconButton,
        PhosphorIconsLight.caretLeft,
      );
      expect(tester.widget<IconButton>(previous).onPressed, isNull);
    },
  );

  testWidgets('overlapping lessons are drawn side by side', (tester) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
      _lesson('b', 'Programmering 1', 1, 9, 0, 12, 30),
    ];

    await tester.pumpWidget(await _grid(lessons: lessons, weekStart: monday));
    await tester.pumpAndSettle();

    // Both are on screen, so neither was drawn over the other.
    expect(find.text('Matematik 5'), findsOne);
    expect(find.text('Programmering 1'), findsOne);

    final first = tester.getTopLeft(find.text('Matematik 5'));
    final second = tester.getTopLeft(find.text('Programmering 1'));

    // Side by side means the later lesson starts further right in the same day
    // column, not lower in a column of its own.
    expect(second.dx, greaterThan(first.dx));

    // The day is split between them, so each block is about half of it and the
    // two abut with nothing of the day left over between them.
    final firstRect = tester.getRect(_blockOf(find.text('Matematik 5')));
    final secondRect = tester.getRect(_blockOf(find.text('Programmering 1')));
    expect(firstRect.width, closeTo(secondRect.width, 0.5));
    final span =
        math.max(firstRect.right, secondRect.right) -
        math.min(firstRect.left, secondRect.left);
    // Half the day each, and the two halves put back together make the day.
    expect(firstRect.width * 2, lessThan(span));
    expect(firstRect.width * 2, greaterThan(span * 0.85));

    // Both lessons still start at their own hour, so the later one is further
    // down the grid even though it shares the horizontal space.
    expect(second.dy, greaterThan(first.dy));
  });

  testWidgets('a lesson that does not overlap is not narrowed', (tester) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
      _lesson('b', 'Programmering 1', 1, 13, 0, 15, 50),
    ];

    await tester.pumpWidget(await _grid(lessons: lessons, weekStart: monday));
    await tester.pumpAndSettle();

    final first = tester.getTopLeft(find.text('Matematik 5'));
    final second = tester.getTopLeft(find.text('Programmering 1'));
    // The second lesson starts in the same column and at its own hour, so the
    // one that does not clash takes the full width.
    expect((second.dx - first.dx).abs(), lessThan(4));
    expect(second.dy, greaterThan(first.dy));

    // Its block is the whole day column, which is far wider than the half a
    // lesson that clashes would get.
    final block = tester.getRect(_blockOf(find.text('Programmering 1')));
    expect(block.width, greaterThan(_timeAxisWidth * 2));
  });

  testWidgets('a hidden lesson is left out of the grid', (tester) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
      _lesson('b', 'Programmering 1', 1, 8, 0, 11, 30),
    ];

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        hiddenLessonGuids: const {'b'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Matematik 5'), findsOne);
    expect(find.text('Programmering 1'), findsNothing);
  });

  testWidgets('tapping a lesson reports which one was tapped', (tester) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
    ];
    final tapped = <Skola24ScheduleLesson>[];

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        onLessonPressed: tapped.add,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Matematik 5'));
    await tester.pumpAndSettle();

    expect(tapped, hasLength(1));
    expect(tapped.single.name, 'Matematik 5');
  });

  testWidgets('a preferred lesson takes the ones it overlaps out of the day', (
    tester,
  ) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
      _lesson('b', 'Programmering 1', 1, 9, 0, 12, 30),
    ];

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        preferredLessonGuids: const {'a'},
      ),
    );
    await tester.pumpAndSettle();

    // The preferred lesson is shown, and the one it clashes with is not.
    expect(find.text('Matematik 5'), findsOne);
    expect(find.text('Programmering 1'), findsNothing);
  });

  testWidgets('two preferred lessons still share the day', (tester) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
      _lesson('b', 'Programmering 1', 1, 9, 0, 12, 30),
    ];

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        preferredLessonGuids: const {'a', 'b'},
      ),
    );
    await tester.pumpAndSettle();

    // Neither gives way to the other, so both stay and both are drawn.
    expect(find.text('Matematik 5'), findsOne);
    expect(find.text('Programmering 1'), findsOne);
  });

  testWidgets('a preferred lesson does not hide one it never touches', (
    tester,
  ) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
      _lesson('b', 'Programmering 1', 1, 13, 0, 15, 50),
    ];

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        preferredLessonGuids: const {'a'},
      ),
    );
    await tester.pumpAndSettle();

    // The later lesson is a different part of the day, so it is untouched.
    expect(find.text('Matematik 5'), findsOne);
    expect(find.text('Programmering 1'), findsOne);
  });

  testWidgets('hiding wins over preferring the same lesson', (tester) async {
    final monday = DateTime(2026, 11, 23);
    final lessons = <Skola24ScheduleLesson>[
      _lesson('a', 'Matematik 5', 1, 8, 0, 11, 30),
      _lesson('b', 'Programmering 1', 1, 9, 0, 12, 30),
    ];

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        preferredLessonGuids: const {'a'},
        hiddenLessonGuids: const {'a'},
      ),
    );
    await tester.pumpAndSettle();

    // A hidden lesson is out of the timetable regardless of what it wins.
    expect(find.text('Matematik 5'), findsNothing);
    expect(find.text('Programmering 1'), findsOne);
  });

  testWidgets('hiding a lesson keeps the grid scrolled where it was', (
    tester,
  ) async {
    final monday = DateTime(2026, 11, 23);
    // A week tall enough to scroll: lessons spread across many hours.
    final lessons = <Skola24ScheduleLesson>[
      for (var hour = 6; hour < 20; hour++)
        _lesson('a$hour', 'Lektion $hour', 1, hour, 0, hour + 1, 0),
    ];
    final controller = ScrollController();

    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        scrollController: controller,
      ),
    );
    await tester.pumpAndSettle();

    // Scroll well down the grid, then let a settings change settle, which
    // rebuilds the whole page exactly as hiding a lesson does.
    await tester.drag(find.byType(WeekTimetable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    final scrolled = controller.offset;
    expect(scrolled, greaterThan(100));

    // Rebuild the page with a lesson hidden, as the settings change would.
    await tester.pumpWidget(
      await _grid(
        lessons: lessons,
        weekStart: monday,
        hiddenLessonGuids: const {'a10'},
        scrollController: controller,
      ),
    );
    await tester.pumpAndSettle();

    // Still where the user left it, not back at the top.
    expect(controller.offset, closeTo(scrolled, 1));
  });
}

Future<Widget> _grid({
  required List<Skola24ScheduleLesson> lessons,
  required DateTime weekStart,
  bool hasPrevious = true,
  bool hasNext = true,
  bool useScheduleColors = true,
  Set<String> hiddenLessonGuids = const {},
  Set<String> preferredLessonGuids = const {},
  ValueChanged<Skola24ScheduleLesson>? onLessonPressed,
  ScrollController? scrollController,
}) async {
  final settings = SettingsCubit(await SharedPreferences.getInstance());
  if (!useScheduleColors) {
    await settings.changeUseScheduleColors(false);
  }
  return MultiBlocProvider(
    providers: [BlocProvider<SettingsCubit>.value(value: settings)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: WeekTimetable(
          lessons: lessons,
          weekStart: weekStart,
          hasPrevious: hasPrevious,
          hasNext: hasNext,
          onPrevious: () {},
          onNext: () {},
          onToday: () {},
          hiddenLessonGuids: hiddenLessonGuids,
          preferredLessonGuids: preferredLessonGuids,
          onLessonPressed: onLessonPressed,
          scrollController: scrollController,
        ),
      ),
    ),
  );
}
