import 'package:flow/helpers/date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void _prepareDateLocale(String locale) {
  // A plain unit test has no Flutter localisations to lean on, and `intl`
  // refuses to build a formatter for a locale whose data was never loaded.
  initializeDateFormatting(locale);
}

void main() {
  test('standalone Swedish date labels capitalize date words', () {
    expect(
      capitalizeDateLabel('söndag 29 november 2026'),
      'Söndag 29 November 2026',
    );
    expect(capitalizeDateLabel('torsdag'), 'Torsdag');
    expect(capitalizeDateLabel('29 nov.'), '29 Nov.');
  });

  test('date labels keep grammatical function words lowercase', () {
    expect(
      capitalizeDateLabel('onsdagen den 2 september'),
      'Onsdagen den 2 September',
    );
  });

  test('a single word starts with a capital letter', () {
    // The rule the interface follows: a label that is one word on its own is
    // capitalised, even when it is nothing but a date name.
    expect(capitalizeDateLabel('måndag'), 'Måndag');
    expect(capitalizeDateLabel('december'), 'December');
    expect(capitalizeDateLabel('okt'), 'Okt');
  });

  test('a label with a time of day capitalises its date words', () {
    // The settings pages show a stamp rather than a bare date, and the month
    // inside it is still a word on its own.
    expect(
      capitalizeDateLabel('29 november 2026 08:00'),
      '29 November 2026 08:00',
    );
  });

  test('an already capitalised label is left alone', () {
    // Idempotence matters, because the helper runs on every build.
    expect(
      capitalizeDateLabel('söndag 29 november 2026'),
      'Söndag 29 November 2026',
    );
    expect(
      capitalizeDateLabel(capitalizeDateLabel('onsdagen den 2 september')),
      'Onsdagen den 2 September',
    );
  });

  test('nothing is capitalised inside an all-digit label', () {
    expect(capitalizeDateLabel('29'), '29');
    expect(capitalizeDateLabel('29.11.2026'), '29.11.2026');
  });

  test('the extension formats the same label through intl', () {
    // The Swedish locale lowercases weekday and month names, so a bare
    // `format` reads as unfinished next to the rest of the interface.
    _prepareDateLocale('sv');
    final swedish = DateFormat.yMMMMEEEEd('sv');
    final bare = swedish.format(DateTime(2026, 11, 29, 8));
    expect(bare, contains('november'));
    expect(bare[0], isNot('S'));

    final capitalized = swedish.formatCapitalized(DateTime(2026, 11, 29, 8));
    expect(capitalized[0], 'S');
    expect(capitalized, contains('November'));
  });

  test('the daily date heading of the calendar list is a capitalised label', () {
    // The calendar list heads each day with `yMMMMd`, the same shape the week
    // range and the dashboard stamps use.
    _prepareDateLocale('sv');
    final formatter = DateFormat.yMMMMd('sv');
    final bare = formatter.format(DateTime(2026, 11, 29));
    final capitalized = formatter.formatCapitalized(DateTime(2026, 11, 29));
    // The label opens with the day number, so the month word is where the
    // difference shows.
    expect(bare, contains('november'));
    expect(bare, isNot(contains('November')));
    expect(capitalized, contains('November'));
    expect(capitalized, isNot(contains('november')));
  });
}
