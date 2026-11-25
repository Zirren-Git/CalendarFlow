import 'package:flow/api/storage/gtc/interval.dart';
import 'package:flow/pages/settings/gtc_interval_label.dart';
import 'package:flow/src/generated/i18n/app_localizations_en.dart';
import 'package:flow/src/generated/i18n/app_localizations_sv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses minutes when no larger unit represents the interval exactly', () {
    expect(GtcInterval.partsFor(90), (90, GtcIntervalUnit.minutes));
    expect(GtcInterval.partsFor(60), (1, GtcIntervalUnit.hours));
    expect(GtcInterval.partsFor(24 * 60), (1, GtcIntervalUnit.days));
    expect(GtcInterval.partsFor(7 * 24 * 60), (1, GtcIntervalUnit.weeks));
  });

  test('minute input preserves the canonical persisted value', () {
    expect(GtcInterval.tryFromParts(90, GtcIntervalUnit.minutes), 90);
    expect(GtcInterval.tryFromParts(59, GtcIntervalUnit.minutes), isNull);
    expect(
      GtcInterval.tryFromParts(365 * 24 * 60 + 1, GtcIntervalUnit.minutes),
      isNull,
    );
  });

  test('custom input still supports hours, days, and weeks', () {
    expect(GtcInterval.tryFromParts(2, GtcIntervalUnit.hours), 120);
    expect(GtcInterval.tryFromParts(2, GtcIntervalUnit.days), 2 * 24 * 60);
    expect(GtcInterval.tryFromParts(2, GtcIntervalUnit.weeks), 2 * 7 * 24 * 60);
  });

  test('formats a persisted 90-minute interval as minutes', () {
    expect(formatGtcInterval(AppLocalizationsEn(), 90), '90 minutes');
    expect(formatGtcInterval(AppLocalizationsSv(), 90), '90 minuter');
  });

  test('minutes are localized with plural metadata', () {
    expect(AppLocalizationsEn().gtcIntervalMinutes(1), '1 minute');
    expect(AppLocalizationsEn().gtcIntervalMinutes(90), '90 minutes');
    expect(AppLocalizationsSv().gtcIntervalMinutes(1), '1 minut');
    expect(AppLocalizationsSv().gtcIntervalMinutes(90), '90 minuter');
  });
}
