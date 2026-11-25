/// Units offered for a custom GTC synchronization interval.
enum GtcIntervalUnit { minutes, hours, days, weeks }

/// Canonical GTC interval helpers. Durations are persisted as minutes so that
/// changing the presentation unit never changes the stored value.
abstract final class GtcInterval {
  static const int defaultMinutes = 24 * 60;
  static const int minimumMinutes = 60;
  static const int maximumMinutes = 365 * 24 * 60;

  static const Map<int, GtcIntervalUnit> presets = {
    6 * 60: GtcIntervalUnit.hours,
    12 * 60: GtcIntervalUnit.hours,
    defaultMinutes: GtcIntervalUnit.hours,
    2 * 24 * 60: GtcIntervalUnit.days,
    7 * 24 * 60: GtcIntervalUnit.weeks,
  };

  static int multiplier(GtcIntervalUnit unit) => switch (unit) {
    GtcIntervalUnit.minutes => 1,
    GtcIntervalUnit.hours => 60,
    GtcIntervalUnit.days => 24 * 60,
    GtcIntervalUnit.weeks => 7 * 24 * 60,
  };

  /// Converts a user-entered amount and unit to canonical minutes.
  ///
  /// Returns `null` for invalid or out-of-range values.
  static int? tryFromParts(int amount, GtcIntervalUnit unit) {
    if (amount < 1) return null;
    final minutes = amount * multiplier(unit);
    if (minutes < minimumMinutes || minutes > maximumMinutes) return null;
    return minutes;
  }

  /// Selects the most readable unit that exactly represents [minutes].
  static (int amount, GtcIntervalUnit unit) partsFor(int minutes) {
    if (minutes > 0 && minutes % (7 * 24 * 60) == 0) {
      return (minutes ~/ (7 * 24 * 60), GtcIntervalUnit.weeks);
    }
    if (minutes > 0 && minutes % (24 * 60) == 0) {
      return (minutes ~/ (24 * 60), GtcIntervalUnit.days);
    }
    if (minutes > 0 && minutes % 60 == 0) {
      return (minutes ~/ 60, GtcIntervalUnit.hours);
    }
    return (minutes, GtcIntervalUnit.minutes);
  }

  static int normalize(int minutes) =>
      minutes.clamp(minimumMinutes, maximumMinutes).toInt();
}
