import 'package:intl/intl.dart';

/// Lowercase Swedish date words that are visually correct when capitalized.
///
/// The app's UI mostly displays dates as labels rather than inside a Swedish
/// sentence, so `söndag 29 november 2026` looks unfinished next to the rest of
/// the interface. Function words such as `den` are deliberately absent so the
/// locale keeps its grammatical shape.
const Set<String> _dateWordsToCapitalize = <String>{
  // Swedish weekdays and their Calendar/intl short forms.
  'måndag',
  'måndagen',
  'tisdag',
  'tisdagen',
  'onsdag',
  'onsdagen',
  'torsdag',
  'torsdagen',
  'fredag',
  'fredagen',
  'lördag',
  'lördagen',
  'söndag',
  'söndagen',
  'mån',
  'tis',
  'ons',
  'tors',
  'fre',
  'lör',
  'sön',
  // Swedish months and abbreviations.
  'januari',
  'jan',
  'februari',
  'feb',
  'mars',
  'april',
  'apr',
  'maj',
  'juni',
  'jun',
  'juli',
  'jul',
  'augusti',
  'aug',
  'september',
  'sep',
  'oktober',
  'okt',
  'november',
  'nov',
  'december',
  'dec',
  // English date words, for the secondary UI language.
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
  'mon',
  'tue',
  'tues',
  'wed',
  'thu',
  'thur',
  'thurs',
  'fri',
  'sat',
  'sun',
  'january',
  'february',
  'march',
  // `april` is already listed above; the Swedish spelling is identical.
  'may',
  'june',
  'july',
  'august',
  // `september`, `november` and `december` are already listed above.
  'october',
};

final RegExp _letterPattern = RegExp(r'\p{L}', unicode: true);

/// Capitalizes the first letter of [value] without touching the rest.
String capitalizeFirstLetter(String value) {
  if (value.isEmpty) return value;
  return value.substring(0, 1).toUpperCase() + value.substring(1);
}

/// Capitalizes the first letter and recognized date words in a label.
///
/// Dates are separated by spaces in the `intl` output, so each space-separated
/// token can be checked independently. Leading and trailing punctuation such as
/// `29 nov.` stays in place.
String capitalizeDateLabel(String value) {
  if (value.isEmpty) return value;
  return value
      .split(' ')
      .map((token) {
        var start = 0;
        while (start < token.length && !_isLetter(token[start])) {
          start++;
        }
        if (start == token.length) return token;

        var end = token.length;
        while (end > start && !_isLetter(token[end - 1])) {
          end--;
        }
        final word = token.substring(start, end).toLowerCase();
        if (!_dateWordsToCapitalize.contains(word)) return token;

        return token.replaceRange(
          start,
          start + 1,
          token.substring(start, start + 1).toUpperCase(),
        );
      })
      .join(' ');
}

bool _isLetter(String character) => _letterPattern.hasMatch(character);

/// Date formatting for labels that should not contain lowercase date names.
extension CapitalizedDateFormat on DateFormat {
  /// Formats [input] and capitalizes the label's first letter and date words.
  String formatCapitalized(DateTime input) =>
      capitalizeDateLabel(format(input));
}
