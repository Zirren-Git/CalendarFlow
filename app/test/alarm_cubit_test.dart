import 'package:flow/cubits/alarm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('normalizes legacy alarm and notification identifiers', () async {
    final date = DateTime(2026, 7, 22, 8);
    SharedPreferences.setMockInitialValues({
      AlarmState.alarmsKey: [
        Alarm(date: date, title: 'First').toJson(),
        Alarm(date: date, title: 'Second').toJson(),
      ],
    });

    final cubit = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(cubit.close);
    final alarms = cubit.state.alarms;

    expect(alarms, hasLength(2));
    expect(alarms.map((alarm) => alarm.id).toSet(), hasLength(2));
    expect(alarms.every((alarm) => alarm.id.isNotEmpty), isTrue);
    expect(alarms.map((alarm) => alarm.notificationId).toSet(), hasLength(2));
    expect(alarms.every((alarm) => alarm.notificationId > 0), isTrue);

    await Future<void>.delayed(Duration.zero);
    final stored = (await SharedPreferences.getInstance()).getStringList(
      AlarmState.alarmsKey,
    );
    expect(stored, isNotNull);
    expect(
      stored!.map(AlarmMapper.fromJson).every((alarm) => alarm.id.isNotEmpty),
      isTrue,
    );
  });

  test(
    'one event keeps several alarms and other events stay untouched',
    () async {
      final start = DateTime.now().add(const Duration(days: 2));
      SharedPreferences.setMockInitialValues({});

      final cubit = AlarmCubit(await SharedPreferences.getInstance());
      addTearDown(cubit.close);
      // Scheduling itself needs a platform notification plugin, which the unit
      // test environment does not provide; the alarm is still stored.
      await cubit.addAlarm(Alarm(date: start, title: 'Standalone'));

      await cubit.setAlarmsForEvent('event-1', [
        Alarm(
          date: start.subtract(const Duration(days: 1)),
          title: 'One day before',
          eventId: 'event-1',
          offsetMinutes: 1440,
        ),
        Alarm(
          date: start.subtract(const Duration(minutes: 10)),
          title: 'Ten minutes before',
          eventId: 'event-1',
          offsetMinutes: 10,
        ),
      ]);

      final forEvent = cubit.alarmsForEvent('event-1');
      expect(forEvent, hasLength(2));
      // Sorted by alarm date, so the one-day-before alarm comes first.
      expect(
        forEvent.map((alarm) => alarm.offsetMinutes).toList(),
        equals([1440, 10]),
      );
      for (final alarm in forEvent) {
        expect(alarm.eventId, 'event-1');
        expect(alarm.id, isNotEmpty);
        expect(alarm.notificationId, greaterThan(0));
      }
      expect(cubit.alarmsForEvent('event-2'), isEmpty);

      // Replacing the set removes the previous offsets and keeps other alarms.
      await cubit.setAlarmsForEvent('event-1', [
        Alarm(
          date: start.subtract(const Duration(hours: 2)),
          title: 'Two hours before',
          eventId: 'event-1',
          offsetMinutes: 120,
        ),
      ]);
      expect(cubit.alarmsForEvent('event-1').single.offsetMinutes, 120);
      expect(
        cubit.state.alarms.where((alarm) => alarm.eventId == null),
        hasLength(1),
      );

      await cubit.removeAlarmsForEvent('event-1');
      expect(cubit.alarmsForEvent('event-1'), isEmpty);
      expect(cubit.state.alarms, hasLength(1));
    },
  );
}
