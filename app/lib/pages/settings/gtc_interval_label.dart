import 'package:flow/api/storage/gtc/interval.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';

String formatGtcInterval(AppLocalizations localization, int minutes) {
  final (amount, unit) = GtcInterval.partsFor(minutes);
  return switch (unit) {
    GtcIntervalUnit.minutes => localization.gtcIntervalMinutes(amount),
    GtcIntervalUnit.hours => localization.gtcIntervalHours(amount),
    GtcIntervalUnit.days => localization.gtcIntervalDays(amount),
    GtcIntervalUnit.weeks => localization.gtcIntervalWeeks(amount),
  };
}
