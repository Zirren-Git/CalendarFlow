import 'package:flow/cubits/alarm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('a reminder pushed past its own event is dropped', () async {
    // Quiet hours move a reminder later. When that lands it after the thing it
    // announces, the alarm is worse than useless: it rings during or after the
    // lesson and teaches the user to ignore alarms at all.
    final lessonStart = DateTime(2026, 9, 3, 7, 30);
    final cubit = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(cubit.close);

    await cubit.setAlarmsForEvent(
      'lesson-1',
      [
        Alarm(
          // Pushed out of quiet hours to 07:00, which is before the lesson.
          date: DateTime(2026, 9, 3, 7, 0),
          offsetMinutes: 30,
        ),
        Alarm(
          // Pushed to 08:00, which is after a 07:30 lesson has begun.
          date: DateTime(2026, 9, 3, 8, 0),
          offsetMinutes: 30,
        ),
      ],
      eventStart: lessonStart,
    );

    final alarms = cubit.alarmsForEvent('lesson-1');
    expect(alarms, hasLength(1));
    expect(alarms.single.date, DateTime(2026, 9, 3, 7, 0));
  });

  test('a reminder before its event is kept', () async {
    final cubit = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(cubit.close);

    await cubit.setAlarmsForEvent(
      'lesson-2',
      [Alarm(date: DateTime(2026, 9, 3, 8, 45), offsetMinutes: 15)],
      eventStart: DateTime(2026, 9, 3, 9, 0),
    );

    expect(cubit.alarmsForEvent('lesson-2'), hasLength(1));
  });

  test('no event start leaves the alarms alone', () async {
    // The GTC importer places a reminder on the test day at a wall-clock time,
    // which is always after the day begins, so the check does not apply there.
    final cubit = AlarmCubit(await SharedPreferences.getInstance());
    addTearDown(cubit.close);

    await cubit.setAlarmsForEvent('test-1', [
      Alarm(date: DateTime(2026, 9, 3, 21, 0)),
    ]);

    expect(cubit.alarmsForEvent('test-1'), hasLength(1));
  });
}
