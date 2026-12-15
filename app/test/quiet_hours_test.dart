import 'package:flow/cubits/alarm.dart';
import 'package:flutter_test/flutter_test.dart';

const _dayStart = 8 * 60;
const _dayEnd = 14 * 60;
const _quietStart = 22 * 60;
const _quietEnd = 7 * 60;

DateTime _time(int hour, int minute, {int second = 0}) =>
    DateTime(2026, 9, 3, hour, minute, second);

void main() {
  group('applyQuietHours', () {
    test('quiet hours that are switched off change nothing', () {
      final date = _time(23, 30);
      expect(
        applyQuietHours(
          date,
          enabled: false,
          startMinute: _quietStart,
          endMinute: _quietEnd,
        ),
        date,
      );
    });

    group('a window inside one day', () {
      test('a reminder inside the window moves to the end of it', () {
        expect(
          applyQuietHours(
            _time(9, 30),
            enabled: true,
            startMinute: _dayStart,
            endMinute: _dayEnd,
          ),
          DateTime(2026, 9, 3, 14, 0),
        );
      });

      test('a reminder before the window is left alone', () {
        expect(
          applyQuietHours(
            _time(7, 59),
            enabled: true,
            startMinute: _dayStart,
            endMinute: _dayEnd,
          ),
          _time(7, 59),
        );
      });

      test('the moment the window starts is still inside it', () {
        expect(
          applyQuietHours(
            _time(8, 0),
            enabled: true,
            startMinute: _dayStart,
            endMinute: _dayEnd,
          ),
          DateTime(2026, 9, 3, 14, 0),
        );
      });

      test('the moment the window ends is outside it', () {
        // The minute of the result is the same either way, so the seconds are
        // what actually separate the two readings: inside the window a
        // reminder is moved to a whole minute and loses its seconds, outside
        // it is returned as it was and keeps them.
        expect(
          applyQuietHours(
            _time(14, 0, second: 45),
            enabled: true,
            startMinute: _dayStart,
            endMinute: _dayEnd,
          ),
          DateTime(2026, 9, 3, 14, 0, 45),
        );
      });
    });

    group('a window that crosses midnight', () {
      test('an evening reminder moves to the next morning', () {
        expect(
          applyQuietHours(
            _time(23, 15),
            enabled: true,
            startMinute: _quietStart,
            endMinute: _quietEnd,
          ),
          DateTime(2026, 9, 4, 7, 0),
        );
      });

      test('a small-hours reminder moves to the same morning', () {
        expect(
          applyQuietHours(
            _time(3, 15),
            enabled: true,
            startMinute: _quietStart,
            endMinute: _quietEnd,
          ),
          DateTime(2026, 9, 3, 7, 0),
        );
      });

      test('a daytime reminder is left alone', () {
        expect(
          applyQuietHours(
            _time(12, 0),
            enabled: true,
            startMinute: _quietStart,
            endMinute: _quietEnd,
          ),
          _time(12, 0),
        );
      });

      test('the moment the window starts is still inside it', () {
        expect(
          applyQuietHours(
            _time(22, 0),
            enabled: true,
            startMinute: _quietStart,
            endMinute: _quietEnd,
          ),
          DateTime(2026, 9, 4, 7, 0),
        );
      });

      test('the moment the window ends is outside it', () {
        expect(
          applyQuietHours(
            _time(7, 0, second: 45),
            enabled: true,
            startMinute: _quietStart,
            endMinute: _quietEnd,
          ),
          DateTime(2026, 9, 3, 7, 0, 45),
        );
      });
    });

    test('a window of zero length is read as empty, not as the whole day', () {
      // Midnight to midnight could be read as covering every minute, but that
      // would push every reminder to midnight itself, which is not a useful
      // alarm. Reading it as an empty window leaves reminders alone instead.
      expect(
        applyQuietHours(
          _time(13, 0),
          enabled: true,
          startMinute: 0,
          endMinute: 0,
        ),
        _time(13, 0),
      );
    });

    test('the seconds of the original time are not carried into the new one', () {
      // The end of the window is a whole minute, so a stray second would make
      // the alarm read oddly.
      expect(
        applyQuietHours(
          _time(9, 30, second: 45),
          enabled: true,
          startMinute: _dayStart,
          endMinute: _dayEnd,
        ),
        DateTime(2026, 9, 3, 14, 0),
      );
    });
  });
}
