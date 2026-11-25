/// Strict date-time parsing shared by the GTC parser and JSON models.
library;

final RegExp _dateTimePattern = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})'
  r'(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.(\d{1,6}))?)?'
  r'(Z|[+-]\d{2}:\d{2})?)?$',
);

/// Parses an ISO-8601 date or date-time without accepting overflowed fields.
///
/// Dart's `DateTime.tryParse` normalizes values such as `2026-02-30`. GTC
/// timestamps identify upstream records, so accepting a normalized value
/// would silently change an activity's identity. This parser validates the
/// calendar and clock components before delegating to `DateTime.parse`.
DateTime? tryParseGtcDateTime(String value) {
  final trimmed = value.trim();
  final match = _dateTimePattern.firstMatch(trimmed);
  if (match == null) return null;

  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (year < 1 ||
      month < 1 ||
      month > 12 ||
      day < 1 ||
      day > _daysInMonth(year, month)) {
    return null;
  }

  final hourText = match.group(4);
  if (hourText != null) {
    final hour = int.parse(hourText);
    final minute = int.parse(match.group(5)!);
    final second = int.parse(match.group(6) ?? '0');
    if (hour > 23 || minute > 59 || second > 59) return null;

    final offset = match.group(8);
    if (offset != null && offset != 'Z') {
      final offsetHour = int.parse(offset.substring(1, 3));
      final offsetMinute = int.parse(offset.substring(4, 6));
      if (offsetHour > 23 || offsetMinute > 59) return null;
    }
  }

  try {
    return DateTime.parse(trimmed.replaceFirst(' ', 'T'));
  } on FormatException {
    return null;
  }
}

int _daysInMonth(int year, int month) => switch (month) {
  2 => _isLeapYear(year) ? 29 : 28,
  4 || 6 || 9 || 11 => 30,
  _ => 31,
};

bool _isLeapYear(int year) =>
    year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
