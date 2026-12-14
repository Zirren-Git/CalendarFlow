/// ISO week arithmetic for the Skola24 schedule viewer.
library;

/// The Monday of the ISO week [year]-[week].
///
/// ISO weeks start on Monday and week 1 is the week that contains the first
/// Thursday of the year, so weeks 52 and 53 belong to the adjacent year
/// depending on the calendar.
///
/// The result is a local date at midnight.
DateTime isoWeekStart(int year, int week) {
  if (week < 1 || week > 53) {
    throw ArgumentError.value(week, 'week', 'Must be between 1 and 53.');
  }

  // The ordinal day of January 4th is always in ISO week 1.
  final january4 = DateTime(year, 1, 4);
  // ISO weekday: Monday is 1 through Sunday is 7. `DateTime.weekday` is
  // Monday is 1 through Sunday is 7 as well.
  final week1Monday = DateTime(year, 1, 4 - (january4.weekday - 1));

  final monday = week1Monday.add(Duration(days: 7 * (week - 1)));
  // A week beyond the last week of the requested year belongs to the next
  // year. The caller asked for [year], so move to the last week instead.
  if (monday.year != year) {
    return week1Monday.add(Duration(days: 7 * (week - 2)));
  }
  return monday;
}

/// The Monday of the ISO week that contains [date].
///
/// The result is a local date at midnight.
DateTime isoWeekMondayOf(DateTime date) {
  final midnight = DateTime(date.year, date.month, date.day);
  return midnight.subtract(Duration(days: midnight.weekday - 1));
}

/// The ISO week number of [date].
int isoWeekNumber(DateTime date) {
  final thursday = _thursdayOf(date);
  final year = thursday.year;
  final january4 = DateTime(year, 1, 4);
  // The first Thursday of the year always falls in ISO week 1.
  final firstThursday = january4.add(
    Duration(days: 4 - january4.weekday),
  );
  final days = thursday.difference(firstThursday).inDays;
  return 1 + days ~/ 7;
}

/// The ISO week-year of [date].
int isoWeekYear(DateTime date) => _thursdayOf(date).year;

/// The Thursday of the ISO week that contains [date].
///
/// The week-year of an ISO week is the year of its Thursday.
DateTime _thursdayOf(DateTime date) {
  final midnight = DateTime(date.year, date.month, date.day);
  return midnight.add(Duration(days: 4 - midnight.weekday));
}
