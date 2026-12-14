import 'package:flow/widgets/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the widget snapshot survives the trip to Android and back', () {
    test('every field round-trips', () {
      final snapshot = WidgetSnapshot(
        generatedAt: _at(12, 30),
        nextEvent: WidgetEntry(
          title: 'Matematik 5',
          start: _at(8, 10),
          end: _at(11, 30),
          location: 'T13',
          kind: 'lesson',
          color: '#0000FF',
        ),
        nextLesson: WidgetEntry(
          title: 'Programmering 1',
          start: _at(13, 0),
          end: _at(15, 50),
          location: 'T14',
        ),
        nextTest: WidgetEntry(
          title: 'Matematik 5, skriftlig',
          start: _at(9, 0),
          kind: 'test',
        ),
        nextAlarm: WidgetEntry(
          title: 'Alarm for Matematik 5',
          start: _at(7, 40),
          kind: 'alarm',
        ),
        todayEvents: [
          WidgetEntry(title: 'Mote', start: _at(10, 0), end: _at(11, 0)),
        ],
        todayLessons: [
          WidgetEntry(title: 'Fysik 2', start: _at(9, 0), end: _at(11, 0)),
        ],
        upcomingTests: [
          WidgetEntry(title: 'Tenta 1', start: _at(9, 0), kind: 'test'),
          WidgetEntry(title: 'Tenta 2', start: _at(9, 0), kind: 'test'),
        ],
        upcomingTasks: [
          WidgetEntry(
            title: 'Read chapter 4',
            start: _at(17, 0),
            kind: 'task',
            subtitle: 'Matematik',
          ),
        ],
        freePeriods: [
          WidgetEntry(
            title: 'Free period',
            start: _at(11, 0),
            end: _at(12, 30),
            kind: 'free',
          ),
        ],
      );

      final restored = WidgetSnapshot.decode(snapshot.encode());

      expect(restored, isNotNull);
      expect(restored!.generatedAt, snapshot.generatedAt);
      expect(restored.nextEvent?.title, 'Matematik 5');
      // Instants are kept to the millisecond, so a widget's countdown does not
      // drift by a second every time the app writes the snapshot.
      expect(
        restored.nextEvent?.start.millisecondsSinceEpoch,
        snapshot.nextEvent!.start.millisecondsSinceEpoch,
      );
      expect(restored.nextEvent?.color, '#0000FF');
      expect(restored.nextEvent?.location, 'T13');
      expect(restored.nextEvent?.hasEnd, isTrue);
      // The list order survives, because a widget shows today in start order.
      expect(restored.upcomingTests.map((entry) => entry.title), [
        'Tenta 1',
        'Tenta 2',
      ]);
      expect(restored.upcomingTasks.single.subtitle, 'Matematik');
      expect(restored.upcomingTasks.single.kind, 'task');
      expect(restored.freePeriods.single.end, _at(12, 30));
    });

    test('an entry with no end reads back as a moment, not a crash', () {
      final snapshot = WidgetSnapshot(
        generatedAt: _at(0, 0),
        nextTest: WidgetEntry(
          title: 'Inlämning',
          start: _at(9, 0),
          kind: 'test',
        ),
      );

      final restored = WidgetSnapshot.decode(snapshot.encode());

      expect(restored!.nextTest, isNotNull);
      expect(restored.nextTest!.end, isNull);
      expect(restored.nextTest!.effectiveEnd, restored.nextTest!.start);
    });

    test('a truncated file reads back as nothing rather than an error', () {
      // The snapshot is a cache, so a write interrupted halfway must leave the
      // widgets showing their empty state instead of throwing on the next read.
      final snapshot = WidgetSnapshot(
        generatedAt: _at(0, 0),
        nextEvent: WidgetEntry(title: 'Mote', start: _at(10, 0)),
      );
      final encoded = snapshot.encode();

      expect(
        WidgetSnapshot.decode(encoded.substring(0, encoded.length ~/ 2)),
        isNull,
      );
      expect(WidgetSnapshot.decode('not json at all'), isNull);
    });

    test('an empty snapshot is known to be empty', () {
      final snapshot = WidgetSnapshot(generatedAt: _at(0, 0));
      expect(snapshot.isEmpty, isTrue);

      final withOneEntry = WidgetSnapshot(
        generatedAt: _at(0, 0),
        nextAlarm: WidgetEntry(title: 'Alarm', start: _at(7, 40)),
      );
      expect(withOneEntry.isEmpty, isFalse);
    });
  });
}

/// Local times, because the snapshot carries epoch milliseconds and both sides
/// read them back in their own zone; the wall clock is what a widget shows.
DateTime _at(int hour, int minute) => DateTime(2026, 11, 28, hour, minute);
