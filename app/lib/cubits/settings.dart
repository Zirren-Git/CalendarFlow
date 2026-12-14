import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:dart_mappable/dart_mappable.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flow_gtc/flow_gtc.dart';
import 'package:flow_skola24/flow_skola24.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/storage/gtc/interval.dart';
import '../api/storage/remote/model.dart';
import '../api/storage/skola24/constants.dart';
import '../theme.dart';

part 'settings.mapper.dart';

/// Locale used when the user has not picked one explicitly.
const defaultLocale = 'sv';

/// Time of day an imported reminder with no time of its own is delivered at.
///
/// Half past seven, because that is before a school day starts and after a
/// reasonable night's sleep, so a reminder about today's test is read rather
/// than missed.
const int defaultGtcAlarmTime = 7 * 60 + 30;

/// The reminder time for each weekday, Monday first.
///
/// A list of seven minutes since midnight. Every entry starts at the same time,
/// so a user who wants one time for every day has nothing to change; the
/// per-day choice only matters once they differ.
List<int> defaultGtcAlarmTimes() => List<int>.filled(
  7,
  defaultGtcAlarmTime,
  growable: false,
);

/// Keeps a stored per-day reminder schedule the right shape.
List<int> _normalizedGtcAlarmTimes(Object? stored) {
  if (stored is! List) return defaultGtcAlarmTimes();
  final parsed = <int>[];
  for (final entry in stored) {
    final minute = entry is int ? entry : int.tryParse('$entry');
    if (minute == null) continue;
    parsed.add(_normalizedMinuteOfDay(minute, fallback: defaultGtcAlarmTime));
    if (parsed.length == 7) break;
  }
  if (parsed.length != 7) return defaultGtcAlarmTimes();
  return List<int>.unmodifiable(parsed);
}

@MappableEnum()
enum ThemeDensity {
  system,
  maximize,
  desktop,
  compact,
  comfortable,
  standard;

  VisualDensity toFlutter() => switch (this) {
    ThemeDensity.maximize => const VisualDensity(horizontal: -4, vertical: -4),
    ThemeDensity.desktop => const VisualDensity(horizontal: -3, vertical: -3),
    ThemeDensity.compact => VisualDensity.compact,
    ThemeDensity.comfortable => VisualDensity.comfortable,
    ThemeDensity.standard => VisualDensity.standard,
    ThemeDensity.system => VisualDensity.adaptivePlatformDensity,
  };
}

final class ThemeModeMapper extends SimpleMapper<ThemeMode> {
  const ThemeModeMapper();

  @override
  ThemeMode decode(Object value) {
    return ThemeMode.values.byName(value.toString());
  }

  @override
  String encode(ThemeMode value) {
    return value.name;
  }
}

@MappableEnum()
enum CalendarView {
  list,
  day,
  week,
  month,
  pending;

  String getLocalizedName(BuildContext context) {
    return switch (this) {
      CalendarView.list => AppLocalizations.of(context).list,
      CalendarView.day => AppLocalizations.of(context).day,
      CalendarView.week => AppLocalizations.of(context).week,
      CalendarView.month => AppLocalizations.of(context).month,
      CalendarView.pending => AppLocalizations.of(context).pending,
    };
  }

  IconGetter get icon {
    return switch (this) {
      CalendarView.list => IconGetter(
        PhosphorIconsLight.list,
        PhosphorIconsFill.list,
      ),
      CalendarView.day => IconGetter(
        PhosphorIconsLight.calendar,
        PhosphorIconsFill.calendar,
      ),
      CalendarView.week => IconGetter(
        PhosphorIconsLight.columns,
        PhosphorIconsFill.columns,
      ),
      CalendarView.month => IconGetter(
        PhosphorIconsLight.gridNine,
        PhosphorIconsFill.gridNine,
      ),
      CalendarView.pending => IconGetter(
        PhosphorIconsLight.clock,
        PhosphorIconsFill.clock,
      ),
    };
  }
}

@MappableClass(includeCustomMappers: [ThemeModeMapper()])
class FlowSettings with FlowSettingsMappable, LeapSettings {
  static const String localeKey = 'locale';
  final String locale;
  static const String themeModeKey = 'themeMode';
  final ThemeMode themeMode;
  static const String nativeTitleBarKey = 'nativeTitleBar';
  @override
  final bool nativeTitleBar;
  static const String designKey = 'design';
  final String design;

  /// Main colour of the custom design, as `#RRGGBB`. Only read when [design]
  /// is the custom design; every other design ignores it.
  static const String customPrimaryKey = 'customPrimary';
  final String customPrimary;

  /// Accent colour of the custom design, as `#RRGGBB`.
  static const String customAccentKey = 'customAccent';
  final String customAccent;

  /// Whether the custom design paints its two colours as a gradient.
  static const String customGradientKey = 'customGradient';
  final bool customGradient;
  static const String syncModeKey = 'syncMode';
  final SyncMode syncMode;
  static const String remotesKey = 'remotes';
  final List<RemoteStorage> remotes;
  static const String startOfWeekKey = 'startOfWeek';
  final int startOfWeek;
  static const String densityKey = 'density';
  final ThemeDensity density;
  static const String highContrastKey = 'highContrast';
  final bool highContrast;

  /// Whether lesson and event reminders may be delivered.
  ///
  /// Defaults to on because a timetable that cannot tell you a lesson is about
  /// to start is not doing its job. Turning it off is a real choice the user
  /// makes, in the onboarding or in the settings, and it is honoured by not
  /// scheduling rather than by scheduling silently.
  static const String notificationsEnabledKey = 'notificationsEnabled';
  final bool notificationsEnabled;
  static const String calendarViewKey = 'calendarView';
  final CalendarView calendarView;
  static const String gtcEnabledKey = 'gtcEnabled';
  final bool gtcEnabled;
  static const String gtcClassCodeKey = 'gtcClassCode';
  final String gtcClassCode;
  static const String gtcIntervalMinutesKey = 'gtcIntervalMinutes';
  final int gtcIntervalMinutes;
  static const String onboardingCompletedKey = 'onboardingCompleted';
  final bool onboardingCompleted;

  /// Alarm offsets, in minutes before an event start, applied to events
  /// imported from GTC.
  static const String gtcAlarmOffsetsKey = 'gtcAlarmOffsets';
  final List<int> gtcAlarmOffsets;

  /// Time of day an imported reminder is delivered at, as minutes since
  /// midnight, for the entries that carry no time of their own.
  ///
  /// The upstream schedule lists a test with a calendar date and nothing else,
  /// so its start is midnight at the beginning of the day. Subtracting an
  /// offset from that puts the reminder at half past eleven the evening
  /// *before*, which is not a time anyone wants to be told about tomorrow's
  /// exam. Those reminders are placed at this time on the day of the test
  /// instead; an entry with a real time of day, such as a lesson, keeps its
  /// offset.
  static const String gtcAlarmTimesKey = 'gtcAlarmTimes';
  final List<int> gtcAlarmTimes;

  /// Identifiers of imported events whose alarms this app created, so alarms
  /// can be pruned when an entry disappears from the upstream schedule.
  static const String gtcAlarmEventIdsKey = 'gtcAlarmEventIds';
  final List<String> gtcAlarmEventIds;

  /// Whether the tests get a tab of their own, beside the schedule tab.
  ///
  /// Off, the tests only exist inside the calendar, mixed in with everything
  /// else. On, they are also shown on a tab of their own, and the calendar's
  /// category filters for them and for lessons stop offering those categories,
  /// because a separate tab is where they are read now.
  static const String gtcTestsTabKey = 'gtcTestsTab';
  final bool gtcTestsTab;

  /// Tests the user chose to exclude, by upstream activity id.
  ///
  /// The same rule as for lessons: an excluded test is left off its tab, is not
  /// written into the calendar, and raises no reminder.
  static const String gtcHiddenTestsKey = 'gtcHiddenTests';
  final List<String> gtcHiddenTests;

  /// Whether the tests are also written into the calendar.
  ///
  /// Off, they are read only on their own tab, which is what the user asked for
  /// when they turned that tab on: a test belongs in one place, and the tab is
  /// the one that shows it in date order with its date. On, they are
  /// additionally installed as ordinary calendar items, where they sit next to
  /// the user's own events and can be edited locally. Reminders work either
  /// way, because they follow the fetched schedule rather than the calendar.
  ///
  /// The default is on, so a user who never asked for the tab sees exactly what
  /// they saw before.
  static const String gtcImportToCalendarKey = 'gtcImportToCalendar';
  final bool gtcImportToCalendar;

  /// Whether the tests tab also lists the tests that already happened.
  ///
  /// Off, which is the default, the tab starts at today and only shows what is
  /// still ahead of the user. On, the whole fetched timetable is kept so the
  /// past is there to look back at. The choice is only about this tab: the
  /// calendar, the alarms and the imported events behave the same either way,
  /// because a test that already happened is not a reminder any more but is
  /// still a record of it.
  static const String gtcShowPastTestsKey = 'gtcShowPastTests';
  final bool gtcShowPastTests;

  /// Skola24 schedule viewer settings.
  ///
  /// Skola24 is the official school timetable. A class schedule and a single
  /// person's schedule are supported; the person is chosen by ID.
  static const String skola24EnabledKey = 'skola24Enabled';
  final bool skola24Enabled;
  static const String skola24HostKey = 'skola24Host';
  final String skola24Host;
  static const String skola24SchoolNameKey = 'skola24SchoolName';
  final String skola24SchoolName;
  static const String skola24UnitGuidKey = 'skola24UnitGuid';
  final String skola24UnitGuid;
  static const String skola24SchoolYearGuidKey = 'skola24SchoolYearGuid';
  final String skola24SchoolYearGuid;
  static const String skola24ClassCodeKey = 'skola24ClassCode';
  final String skola24ClassCode;
  static const String skola24PersonIdKey = 'skola24PersonId';
  final String skola24PersonId;
  static const String skola24IntervalMinutesKey = 'skola24IntervalMinutes';
  final int skola24IntervalMinutes;
  static const String skola24ScopeKey = 'skola24Scope';
  final String skola24Scope;

  /// How many weeks ahead of the current week are imported.
  static const String skola24WeeksAheadKey = 'skola24WeeksAhead';
  final int skola24WeeksAhead;

  /// How many weeks behind the current week are imported.
  static const String skola24WeeksBehindKey = 'skola24WeeksBehind';
  final int skola24WeeksBehind;

  /// Whether lessons are also written into the main calendar.
  ///
  /// The schedule tab always shows the timetable on its own. With this on, the
  /// lessons are additionally installed as ordinary calendar items, so they sit
  /// next to the user's own events and can be edited locally. With it off the
  /// main calendar is left alone and the schedule stays in one place. Reminders
  /// work either way.
  static const String skola24ImportToCalendarKey = 'skola24ImportToCalendar';
  final bool skola24ImportToCalendar;

  /// Alarm offsets, in minutes before an event start, applied to events
  /// imported from Skola24.
  static const String skola24AlarmOffsetsKey = 'skola24AlarmOffsets';
  final List<int> skola24AlarmOffsets;

  /// Lessons the user chose to hide from the schedule tab, by lesson guid.
  ///
  /// Skola24 publishes a class's whole timetable, so two subjects can claim the
  /// same slot for different groups. Hiding a lesson is how the user says which
  /// of the overlapping ones they care about, and the choice is remembered so it
  /// survives a re-fetch and a restart.
  static const String skola24HiddenLessonsKey = 'skola24HiddenLessons';
  final List<String> skola24HiddenLessons;

  /// Lessons that win when they overlap another, by lesson guid.
  ///
  /// Skola24 can publish two subjects into the same slot for different groups.
  /// A lesson marked preferred is the one the user follows: anything that
  /// clashes with it is not drawn in that slot. Both are left alone when they
  /// are both preferred, and a preferred lesson still has to be visible for
  /// this to mean anything, so hiding it takes precedence.
  static const String skola24PreferredLessonsKey = 'skola24PreferredLessons';
  final List<String> skola24PreferredLessons;

  /// Lessons the user chose to be reminded about, by lesson guid.
  ///
  /// Empty means every lesson, which is the behaviour before this choice
  /// existed, so nobody's reminders change just by upgrading. Once a lesson is
  /// added, only the lessons named here and their reminders are kept; the rest
  /// are still shown in the timetable but raise nothing. This is the same
  /// shape the calendar category filter uses: it selects, and an empty
  /// selection means "all of them" rather than "none of them".
  ///
  /// The choice is per lesson, not per occurrence, because the upstream guid is
  /// stable while the dates change. Turning a lesson's reminder on for one
  /// week therefore covers every week it appears in.
  static const String skola24NotifiedLessonsKey = 'skola24NotifiedLessons';
  final List<String> skola24NotifiedLessons;

  /// Identifiers of imported events whose alarms this app created, so alarms
  /// can be pruned when an entry disappears from the upstream schedule.
  static const String skola24AlarmEventIdsKey = 'skola24AlarmEventIds';
  final List<String> skola24AlarmEventIds;

  /// Saved timetable filters, as JSON strings.
  ///
  /// Each entry is a `Skola24FilterPreset` encoded with `jsonEncode`, so a
  /// filter keeps its subject, teacher and room without the settings class
  /// knowing about the schedule tab.
  static const String skola24SavedFiltersKey = 'skola24SavedFilters';
  final List<String> skola24SavedFilters;

  /// Whether imported reminders are moved out of quiet hours.
  static const String alarmQuietHoursEnabledKey = 'alarmQuietHoursEnabled';
  final bool alarmQuietHoursEnabled;

  /// Minute of the day quiet hours start. Values are clamped to 0..1439.
  static const String alarmQuietStartKey = 'alarmQuietStart';
  final int alarmQuietStart;

  /// Minute of the day quiet hours end. Values are clamped to 0..1439.
  static const String alarmQuietEndKey = 'alarmQuietEnd';
  final int alarmQuietEnd;

  /// Default snooze length in minutes for user-created alarms.
  static const String alarmSnoozeMinutesKey = 'alarmSnoozeMinutes';
  final int alarmSnoozeMinutes;

  /// Whether lessons show the colour of their subject on the school's own
  /// timetable.
  ///
  /// Skola24 paints every subject in its own colour. Turned off, every lesson
  /// is shown in [lessonColor] instead, which keeps the calendar calm.
  static const String useScheduleColorsKey = 'useScheduleColors';
  final bool useScheduleColors;

  /// Colour of lessons when they do not use the colour of their subject, as
  /// `#RRGGBB`. Empty falls back to the built-in lesson colour.
  static const String lessonColorKey = 'lessonColor';
  final String lessonColor;

  /// Colour of exams, as `#RRGGBB`. Empty falls back to the built-in exam
  /// colour.
  static const String examColorKey = 'examColor';
  final String examColor;

  const FlowSettings({
    this.locale = defaultLocale,
    this.themeMode = ThemeMode.system,
    this.nativeTitleBar = false,
    this.design = '',
    this.customPrimary = kCustomDefaultPrimaryHex,
    this.customAccent = kCustomDefaultAccentHex,
    this.customGradient = false,
    this.syncMode = SyncMode.noMobile,
    this.remotes = const [],
    this.startOfWeek = 0,
    this.density = ThemeDensity.system,
    this.highContrast = false,
    this.notificationsEnabled = true,
    this.calendarView = CalendarView.list,
    this.gtcEnabled = false,
    this.gtcClassCode = '',
    this.gtcIntervalMinutes = 1440,
    this.onboardingCompleted = false,
    this.gtcAlarmOffsets = const [10],
    this.gtcAlarmTimes = const [
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
    ],
    this.gtcAlarmEventIds = const [],
    this.gtcTestsTab = false,
    this.gtcHiddenTests = const [],
    this.gtcImportToCalendar = true,
    this.gtcShowPastTests = false,
    this.skola24Enabled = false,
    this.skola24Host = '',
    this.skola24SchoolName = '',
    this.skola24UnitGuid = '',
    this.skola24SchoolYearGuid = '',
    this.skola24ClassCode = '',
    this.skola24PersonId = '',
    this.skola24IntervalMinutes = 1440,
    this.skola24Scope = '',
    this.skola24WeeksAhead = skola24DefaultWeeksAhead,
    this.skola24WeeksBehind = skola24DefaultWeeksBehind,
    this.skola24ImportToCalendar = true,
    this.skola24AlarmOffsets = const [10],
    this.skola24AlarmEventIds = const [],
    this.skola24HiddenLessons = const [],
    this.skola24PreferredLessons = const [],
    this.skola24NotifiedLessons = const [],
    this.skola24SavedFilters = const [],
    this.alarmQuietHoursEnabled = false,
    this.alarmQuietStart = 22 * 60,
    this.alarmQuietEnd = 7 * 60,
    this.alarmSnoozeMinutes = 10,
    this.useScheduleColors = true,
    this.lessonColor = '',
    this.examColor = '',
  });

  factory FlowSettings.fromPrefs(SharedPreferences prefs) => FlowSettings(
    themeMode: ThemeMode.values.byName(
      prefs.getString(themeModeKey) ?? 'system',
    ),
    design: prefs.getString(designKey) ?? '',
    customPrimary: prefs.getString(customPrimaryKey) ?? kCustomDefaultPrimaryHex,
    customAccent: prefs.getString(customAccentKey) ?? kCustomDefaultAccentHex,
    customGradient: prefs.getBool(customGradientKey) ?? false,
    nativeTitleBar: prefs.getBool(nativeTitleBarKey) ?? false,
    locale: prefs.getString(localeKey) ?? defaultLocale,
    syncMode: SyncMode.values.byName(
      prefs.getString(syncModeKey) ?? 'noMobile',
    ),
    remotes:
        prefs.getStringList(remotesKey)?.map((e) {
          if (e.startsWith('"')) {
            e = jsonDecode(e);
          }
          final map = jsonDecode(e) as Map<String, dynamic>;
          if (!map.containsKey('type')) {
            if (map['url'].toString().contains('caldav')) {
              map['type'] = 'caldav';
            } else {
              map['type'] = 'ical';
            }
          }
          return RemoteStorageMapper.fromMap(map);
        }).toList() ??
        [],
    startOfWeek: prefs.getInt(startOfWeekKey) ?? 0,
    density: ThemeDensity.values.byName(
      prefs.getString(densityKey) ?? 'system',
    ),
    highContrast: prefs.getBool(highContrastKey) ?? false,
    notificationsEnabled: prefs.getBool(notificationsEnabledKey) ?? true,
    calendarView: CalendarView.values.byName(
      prefs.getString(calendarViewKey) ?? 'list',
    ),
    gtcEnabled: prefs.getBool(gtcEnabledKey) ?? false,
    gtcClassCode: _normalizedGtcClassCode(
      prefs.getString(gtcClassCodeKey) ?? '',
    ),
    gtcIntervalMinutes: GtcInterval.normalize(
      prefs.getInt(gtcIntervalMinutesKey) ?? GtcInterval.defaultMinutes,
    ),
    onboardingCompleted: prefs.getBool(onboardingCompletedKey) ?? false,
    gtcAlarmOffsets:
        prefs.getStringList(gtcAlarmOffsetsKey)?.map(int.parse).toList() ??
        const [10],
    gtcAlarmTimes: _normalizedGtcAlarmTimes(
      prefs.getStringList(gtcAlarmTimesKey)?.map(int.parse).toList(),
    ),
    gtcAlarmEventIds:
        prefs.getStringList(gtcAlarmEventIdsKey)?.toList() ?? const [],
    gtcTestsTab: prefs.getBool(gtcTestsTabKey) ?? false,
    gtcHiddenTests:
        prefs.getStringList(gtcHiddenTestsKey)?.toList() ?? const [],
    gtcShowPastTests: prefs.getBool(gtcShowPastTestsKey) ?? false,
    gtcImportToCalendar: prefs.getBool(gtcImportToCalendarKey) ?? true,
    skola24Enabled: prefs.getBool(skola24EnabledKey) ?? false,
    skola24Host: (prefs.getString(skola24HostKey) ?? '').trim(),
    skola24SchoolName: (prefs.getString(skola24SchoolNameKey) ?? '').trim(),
    skola24UnitGuid: (prefs.getString(skola24UnitGuidKey) ?? '').trim(),
    skola24SchoolYearGuid: (prefs.getString(skola24SchoolYearGuidKey) ?? '')
        .trim(),
    skola24ClassCode:
        canonicalSkola24ClassCode(prefs.getString(skola24ClassCodeKey) ?? '') ??
        '',
    skola24PersonId: (prefs.getString(skola24PersonIdKey) ?? '').trim(),
    skola24IntervalMinutes: GtcInterval.normalize(
      prefs.getInt(skola24IntervalMinutesKey) ?? GtcInterval.defaultMinutes,
    ),
    skola24Scope: (prefs.getString(skola24ScopeKey) ?? '').trim(),
    skola24WeeksAhead: _normalizedWeeks(
      prefs.getInt(skola24WeeksAheadKey) ?? skola24DefaultWeeksAhead,
      fallback: skola24DefaultWeeksAhead,
    ),
    skola24WeeksBehind: _normalizedWeeks(
      prefs.getInt(skola24WeeksBehindKey) ?? skola24DefaultWeeksBehind,
      fallback: skola24DefaultWeeksBehind,
    ),
    skola24ImportToCalendar: prefs.getBool(skola24ImportToCalendarKey) ?? true,
    skola24AlarmOffsets:
        prefs.getStringList(skola24AlarmOffsetsKey)?.map(int.parse).toList() ??
        const [10],
    skola24AlarmEventIds:
        prefs.getStringList(skola24AlarmEventIdsKey)?.toList() ?? const [],
    skola24HiddenLessons:
        prefs.getStringList(skola24HiddenLessonsKey)?.toList() ?? const [],
    skola24PreferredLessons:
        prefs.getStringList(skola24PreferredLessonsKey)?.toList() ?? const [],
    skola24NotifiedLessons:
        prefs.getStringList(skola24NotifiedLessonsKey)?.toList() ?? const [],
    skola24SavedFilters:
        prefs.getStringList(skola24SavedFiltersKey)?.toList() ?? const [],
    alarmQuietHoursEnabled: prefs.getBool(alarmQuietHoursEnabledKey) ?? false,
    alarmQuietStart: _normalizedMinuteOfDay(
      prefs.getInt(alarmQuietStartKey) ?? 22 * 60,
      fallback: 22 * 60,
    ),
    alarmQuietEnd: _normalizedMinuteOfDay(
      prefs.getInt(alarmQuietEndKey) ?? 7 * 60,
      fallback: 7 * 60,
    ),
    alarmSnoozeMinutes: (prefs.getInt(alarmSnoozeMinutesKey) ?? 10).clamp(
      1,
      120,
    ),
    useScheduleColors: prefs.getBool(useScheduleColorsKey) ?? true,
    lessonColor: _normalizedColor(prefs.getString(lessonColorKey) ?? ''),
    examColor: _normalizedColor(prefs.getString(examColorKey) ?? ''),
  );

  /// Reads a stored colour as `#RRGGBB`, dropping anything malformed.
  ///
  /// The hex digits are upper-cased so that a colour the user typed and the
  /// colour the schedule reports for the same subject compare equal.
  static String _normalizedColor(String value) {
    final trimmed = value.trim();
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(trimmed)) return '';
    return '#${trimmed.substring(1).toUpperCase()}';
  }

  Future<void> saveThemeMode(SharedPreferences prefs) =>
      prefs.setString(themeModeKey, themeMode.name);
  Future<void> saveDesign(SharedPreferences prefs) =>
      prefs.setString(designKey, design);
  Future<void> saveCustomPrimary(SharedPreferences prefs) =>
      prefs.setString(customPrimaryKey, customPrimary);
  Future<void> saveCustomAccent(SharedPreferences prefs) =>
      prefs.setString(customAccentKey, customAccent);
  Future<void> saveCustomGradient(SharedPreferences prefs) =>
      prefs.setBool(customGradientKey, customGradient);
  Future<void> saveNativeTitleBar(SharedPreferences prefs) =>
      prefs.setBool(nativeTitleBarKey, nativeTitleBar);
  Future<void> saveLocale(SharedPreferences prefs) =>
      prefs.setString(localeKey, locale);
  Future<void> saveSyncMode(SharedPreferences prefs) =>
      prefs.setString(syncModeKey, syncMode.name);
  Future<void> saveRemotes(SharedPreferences prefs) =>
      prefs.setStringList(remotesKey, remotes.map((e) => e.toJson()).toList());
  Future<void> saveStartOfWeek(SharedPreferences prefs) =>
      prefs.setInt(startOfWeekKey, startOfWeek);
  Future<void> saveDensity(SharedPreferences prefs) =>
      prefs.setString(densityKey, density.name);
  Future<void> saveNotificationsEnabled(SharedPreferences prefs) =>
      prefs.setBool(notificationsEnabledKey, notificationsEnabled);
  Future<void> saveHighContrast(SharedPreferences prefs) =>
      prefs.setBool(highContrastKey, highContrast);
  Future<void> saveCalendarView(SharedPreferences prefs) =>
      prefs.setString(calendarViewKey, calendarView.name);
  Future<void> saveGtcEnabled(SharedPreferences prefs) =>
      prefs.setBool(gtcEnabledKey, gtcEnabled);
  Future<void> saveGtcClassCode(SharedPreferences prefs) =>
      prefs.setString(gtcClassCodeKey, gtcClassCode);
  Future<void> saveGtcIntervalMinutes(SharedPreferences prefs) =>
      prefs.setInt(gtcIntervalMinutesKey, gtcIntervalMinutes);
  Future<void> saveOnboardingCompleted(SharedPreferences prefs) =>
      prefs.setBool(onboardingCompletedKey, onboardingCompleted);
  Future<void> saveGtcAlarmOffsets(SharedPreferences prefs) =>
      prefs.setStringList(
        gtcAlarmOffsetsKey,
        gtcAlarmOffsets.map((e) => '$e').toList(),
      );
  Future<void> saveGtcAlarmTimes(SharedPreferences prefs) =>
      prefs.setStringList(
        gtcAlarmTimesKey,
        gtcAlarmTimes.map((e) => '$e').toList(),
      );
  Future<void> saveGtcAlarmEventIds(SharedPreferences prefs) =>
      prefs.setStringList(gtcAlarmEventIdsKey, gtcAlarmEventIds);
  Future<void> saveGtcTestsTab(SharedPreferences prefs) =>
      prefs.setBool(gtcTestsTabKey, gtcTestsTab);
  Future<void> saveGtcHiddenTests(SharedPreferences prefs) =>
      prefs.setStringList(gtcHiddenTestsKey, gtcHiddenTests);
  Future<void> saveGtcShowPastTests(SharedPreferences prefs) =>
      prefs.setBool(gtcShowPastTestsKey, gtcShowPastTests);
  Future<void> saveGtcImportToCalendar(SharedPreferences prefs) =>
      prefs.setBool(gtcImportToCalendarKey, gtcImportToCalendar);
  Future<void> saveSkola24Enabled(SharedPreferences prefs) =>
      prefs.setBool(skola24EnabledKey, skola24Enabled);
  Future<void> saveSkola24Host(SharedPreferences prefs) =>
      prefs.setString(skola24HostKey, skola24Host);
  Future<void> saveSkola24SchoolName(SharedPreferences prefs) =>
      prefs.setString(skola24SchoolNameKey, skola24SchoolName);
  Future<void> saveSkola24UnitGuid(SharedPreferences prefs) =>
      prefs.setString(skola24UnitGuidKey, skola24UnitGuid);
  Future<void> saveSkola24SchoolYearGuid(SharedPreferences prefs) =>
      prefs.setString(skola24SchoolYearGuidKey, skola24SchoolYearGuid);
  Future<void> saveSkola24ClassCode(SharedPreferences prefs) =>
      prefs.setString(skola24ClassCodeKey, skola24ClassCode);
  Future<void> saveSkola24PersonId(SharedPreferences prefs) =>
      prefs.setString(skola24PersonIdKey, skola24PersonId);
  Future<void> saveSkola24IntervalMinutes(SharedPreferences prefs) =>
      prefs.setInt(skola24IntervalMinutesKey, skola24IntervalMinutes);
  Future<void> saveSkola24Scope(SharedPreferences prefs) =>
      prefs.setString(skola24ScopeKey, skola24Scope);
  Future<void> saveSkola24WeeksAhead(SharedPreferences prefs) =>
      prefs.setInt(skola24WeeksAheadKey, skola24WeeksAhead);
  Future<void> saveSkola24WeeksBehind(SharedPreferences prefs) =>
      prefs.setInt(skola24WeeksBehindKey, skola24WeeksBehind);
  Future<void> saveSkola24ImportToCalendar(SharedPreferences prefs) =>
      prefs.setBool(skola24ImportToCalendarKey, skola24ImportToCalendar);
  Future<void> saveSkola24AlarmOffsets(SharedPreferences prefs) =>
      prefs.setStringList(
        skola24AlarmOffsetsKey,
        skola24AlarmOffsets.map((e) => '$e').toList(),
      );
  Future<void> saveSkola24AlarmEventIds(SharedPreferences prefs) =>
      prefs.setStringList(skola24AlarmEventIdsKey, skola24AlarmEventIds);
  Future<void> saveSkola24HiddenLessons(SharedPreferences prefs) =>
      prefs.setStringList(skola24HiddenLessonsKey, skola24HiddenLessons);
  Future<void> saveSkola24PreferredLessons(SharedPreferences prefs) =>
      prefs.setStringList(skola24PreferredLessonsKey, skola24PreferredLessons);
  Future<void> saveSkola24NotifiedLessons(SharedPreferences prefs) =>
      prefs.setStringList(skola24NotifiedLessonsKey, skola24NotifiedLessons);
  Future<void> saveSkola24SavedFilters(SharedPreferences prefs) =>
      prefs.setStringList(skola24SavedFiltersKey, skola24SavedFilters);
  Future<void> saveAlarmQuietHoursEnabled(SharedPreferences prefs) =>
      prefs.setBool(alarmQuietHoursEnabledKey, alarmQuietHoursEnabled);
  Future<void> saveAlarmQuietStart(SharedPreferences prefs) =>
      prefs.setInt(alarmQuietStartKey, alarmQuietStart);
  Future<void> saveAlarmQuietEnd(SharedPreferences prefs) =>
      prefs.setInt(alarmQuietEndKey, alarmQuietEnd);
  Future<void> saveAlarmSnoozeMinutes(SharedPreferences prefs) =>
      prefs.setInt(alarmSnoozeMinutesKey, alarmSnoozeMinutes);
  Future<void> saveUseScheduleColors(SharedPreferences prefs) =>
      prefs.setBool(useScheduleColorsKey, useScheduleColors);
  Future<void> saveLessonColor(SharedPreferences prefs) =>
      prefs.setString(lessonColorKey, lessonColor);
  Future<void> saveExamColor(SharedPreferences prefs) =>
      prefs.setString(examColorKey, examColor);

  Future<void> save(SharedPreferences prefs) async {
    await saveThemeMode(prefs);
    await saveDesign(prefs);
    await saveCustomPrimary(prefs);
    await saveCustomAccent(prefs);
    await saveCustomGradient(prefs);
    await saveNativeTitleBar(prefs);
    await saveLocale(prefs);
    await saveSyncMode(prefs);
    await saveRemotes(prefs);
    await saveStartOfWeek(prefs);
    await saveDensity(prefs);
    await saveHighContrast(prefs);
    await saveNotificationsEnabled(prefs);
    await saveCalendarView(prefs);
    await saveGtcEnabled(prefs);
    await saveGtcClassCode(prefs);
    await saveGtcIntervalMinutes(prefs);
    await saveOnboardingCompleted(prefs);
    await saveGtcAlarmOffsets(prefs);
    await saveGtcAlarmTimes(prefs);
    await saveGtcAlarmEventIds(prefs);
    await saveGtcTestsTab(prefs);
    await saveGtcHiddenTests(prefs);
    await saveGtcShowPastTests(prefs);
    await saveGtcImportToCalendar(prefs);
    await saveSkola24Enabled(prefs);
    await saveSkola24Host(prefs);
    await saveSkola24SchoolName(prefs);
    await saveSkola24UnitGuid(prefs);
    await saveSkola24SchoolYearGuid(prefs);
    await saveSkola24ClassCode(prefs);
    await saveSkola24PersonId(prefs);
    await saveSkola24IntervalMinutes(prefs);
    await saveSkola24Scope(prefs);
    await saveSkola24WeeksAhead(prefs);
    await saveSkola24WeeksBehind(prefs);
    await saveSkola24ImportToCalendar(prefs);
    await saveSkola24AlarmOffsets(prefs);
    await saveSkola24AlarmEventIds(prefs);
    await saveSkola24HiddenLessons(prefs);
    await saveSkola24PreferredLessons(prefs);
    await saveSkola24SavedFilters(prefs);
    await saveAlarmQuietHoursEnabled(prefs);
    await saveAlarmQuietStart(prefs);
    await saveAlarmQuietEnd(prefs);
    await saveAlarmSnoozeMinutes(prefs);
    await saveUseScheduleColors(prefs);
    await saveLessonColor(prefs);
    await saveExamColor(prefs);
  }
}

@MappableEnum()
enum SyncMode { always, noMobile, manual }

enum SyncStatus { synced, syncing, error }

String _normalizedGtcClassCode(String value) {
  final normalized = value.trim();
  return isValidGtcClassCode(normalized) ? normalized : '';
}

/// Clamps a number of imported weeks to a sane range.
int _normalizedWeeks(int weeks, {required int fallback}) {
  if (weeks < 0 || weeks > 52) return fallback;
  return weeks;
}

/// How many saved timetable filters are kept.
const int maxSkola24SavedFilters = 12;

/// Keeps a minute of the day inside a real day.
int _normalizedMinuteOfDay(int minute, {required int fallback}) {
  if (minute < 0 || minute > 1439) return fallback;
  return minute;
}

class SettingsCubit extends Cubit<FlowSettings>
    with LeapSettingsBlocBaseMixin<FlowSettings> {
  SettingsCubit(SharedPreferences prefs) : super(FlowSettings.fromPrefs(prefs));

  /// Reads the settings cubit above [context], or null when there is none.
  ///
  /// A settings cubit is always above the app screens. Widgets that can also
  /// be opened on their own, such as the calendar item dialog from a source
  /// dialog, use this so they still build without one and fall back to the
  /// built-in values.
  static SettingsCubit? maybeOf(BuildContext context) {
    try {
      return BlocProvider.of<SettingsCubit>(context, listen: false);
    } on FlutterError {
      // BlocProvider.of reports a missing provider by throwing a
      // FlutterError. A caller that can be opened on its own falls back to
      // the built-in values in that case.
      return null;
    }
  }

  Future<void> _runSave(
    Future<void> Function(SharedPreferences prefs) save,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await save(prefs);
  }

  Future<void> changeThemeMode(ThemeMode mode) {
    emit(state.copyWith(themeMode: mode));
    return _runSave(state.saveThemeMode);
  }

  Future<void> changeDesign(String design) {
    final newState = state.copyWith(design: design);
    emit(newState);
    return _runSave(newState.saveDesign);
  }

  Future<void> changeCustomPrimary(String color) {
    final normalized = FlowSettings._normalizedColor(color);
    final newState = state.copyWith(
      customPrimary: normalized.isEmpty ? kCustomDefaultPrimaryHex : normalized,
    );
    emit(newState);
    return _runSave(newState.saveCustomPrimary);
  }

  Future<void> changeCustomAccent(String color) {
    final normalized = FlowSettings._normalizedColor(color);
    final newState = state.copyWith(
      customAccent: normalized.isEmpty ? kCustomDefaultAccentHex : normalized,
    );
    emit(newState);
    return _runSave(newState.saveCustomAccent);
  }

  Future<void> changeCustomGradient(bool gradient) {
    final newState = state.copyWith(customGradient: gradient);
    emit(newState);
    return _runSave(newState.saveCustomGradient);
  }

  Future<void> changeNativeTitleBar(bool nativeTitleBar) {
    final newState = state.copyWith(nativeTitleBar: nativeTitleBar);
    emit(newState);
    return _runSave(newState.saveNativeTitleBar);
  }

  Future<void> changeLocale(String locale) {
    final newState = state.copyWith(locale: locale);
    emit(newState);
    return _runSave(newState.saveLocale);
  }

  Future<void> changeSyncMode(SyncMode syncMode) {
    final newState = state.copyWith(syncMode: syncMode);
    emit(newState);
    return _runSave(newState.saveSyncMode);
  }

  Future<void> addStorage(RemoteStorage remoteStorage) {
    final newState = state.copyWith(remotes: [...state.remotes, remoteStorage]);
    emit(newState);
    return _runSave(newState.saveRemotes);
  }

  RemoteStorage? getStorage(String name) {
    return state.remotes.firstWhereOrNull((e) => e.identifier == name);
  }

  Future<void> removeStorage(String name) {
    final newState = state.copyWith(
      remotes: state.remotes.where((e) => e.toFilename() != name).toList(),
    );
    emit(newState);
    return _runSave(newState.saveRemotes);
  }

  Future<void> changeStartOfWeek(int startOfWeek) {
    final newState = state.copyWith(startOfWeek: startOfWeek);
    emit(newState);
    return _runSave(newState.saveStartOfWeek);
  }

  Future<void> changeDensity(ThemeDensity density) {
    final newState = state.copyWith(density: density);
    emit(newState);
    return _runSave(newState.saveDensity);
  }

  Future<void> changeHighContrast(bool highContrast) {
    final newState = state.copyWith(highContrast: highContrast);
    emit(newState);
    return _runSave(newState.saveHighContrast);
  }

  Future<void> changeNotificationsEnabled(bool enabled) {
    final newState = state.copyWith(notificationsEnabled: enabled);
    emit(newState);
    return _runSave(newState.saveNotificationsEnabled);
  }

  Future<void> changeCalendarView(CalendarView view) {
    final newState = state.copyWith(calendarView: view);
    emit(newState);
    return _runSave(newState.saveCalendarView);
  }

  Future<void> changeGtcEnabled(bool enabled) {
    final newState = state.copyWith(gtcEnabled: enabled);
    emit(newState);
    return _runSave(newState.saveGtcEnabled);
  }

  Future<void> changeGtcClassCode(String classCode) async {
    final normalized = _normalizedGtcClassCode(classCode);
    if (normalized.isEmpty) {
      throw ArgumentError.value(
        classCode,
        'classCode',
        'Invalid GTC class code.',
      );
    }
    final newState = state.copyWith(gtcClassCode: normalized);
    emit(newState);
    await _runSave(newState.saveGtcClassCode);
  }

  Future<void> changeGtcIntervalMinutes(int minutes) {
    final newState = state.copyWith(
      gtcIntervalMinutes: GtcInterval.normalize(minutes),
    );
    emit(newState);
    return _runSave(newState.saveGtcIntervalMinutes);
  }

  Future<void> importSettings(String data) {
    final decoded = FlowSettingsMapper.fromJson(data);
    final settings = decoded.copyWith(
      remotes: state.remotes,
      gtcClassCode: _normalizedGtcClassCode(decoded.gtcClassCode),
      gtcIntervalMinutes: GtcInterval.normalize(decoded.gtcIntervalMinutes),
      skola24ClassCode:
          canonicalSkola24ClassCode(decoded.skola24ClassCode) ?? '',
      skola24IntervalMinutes: GtcInterval.normalize(
        decoded.skola24IntervalMinutes,
      ),
      skola24WeeksAhead: _normalizedWeeks(
        decoded.skola24WeeksAhead,
        fallback: skola24DefaultWeeksAhead,
      ),
      skola24WeeksBehind: _normalizedWeeks(
        decoded.skola24WeeksBehind,
        fallback: skola24DefaultWeeksBehind,
      ),
      skola24SavedFilters:
          decoded.skola24SavedFilters.length > maxSkola24SavedFilters
          ? decoded.skola24SavedFilters
                .take(maxSkola24SavedFilters)
                .toList(growable: false)
          : decoded.skola24SavedFilters,
      alarmQuietStart: _normalizedMinuteOfDay(
        decoded.alarmQuietStart,
        fallback: state.alarmQuietStart,
      ),
      alarmQuietEnd: _normalizedMinuteOfDay(
        decoded.alarmQuietEnd,
        fallback: state.alarmQuietEnd,
      ),
      alarmSnoozeMinutes: decoded.alarmSnoozeMinutes.clamp(1, 120),
    );
    emit(settings);
    return _runSave(settings.save);
  }

  /// Marks the first-run onboarding as finished so it is not shown again.
  Future<void> completeOnboarding() {
    if (state.onboardingCompleted) return Future.value();
    final newState = state.copyWith(onboardingCompleted: true);
    emit(newState);
    return _runSave(newState.saveOnboardingCompleted);
  }

  /// Sets the alarm offsets used for events imported from GTC.
  Future<void> changeGtcAlarmOffsets(List<int> offsets) {
    final normalized = offsets.map((e) => e < 1 ? 1 : e).toList()..sort();
    final newState = state.copyWith(gtcAlarmOffsets: normalized);
    emit(newState);
    return _runSave(newState.saveGtcAlarmOffsets);
  }

  /// Chooses the time of day an imported reminder without a time of its own is
  /// delivered at.
  ///
  /// Clamped to a minute of the day, so a malformed value cannot put the
  /// reminder somewhere it does not belong.
  Future<void> changeGtcAlarmTime(int weekday, int minuteOfDay) {
    if (weekday < 1 || weekday > 7) {
      throw ArgumentError.value(weekday, 'weekday', 'Must be 1 through 7.');
    }
    final normalized = _normalizedMinuteOfDay(
      minuteOfDay,
      fallback: defaultGtcAlarmTime,
    );
    final times = List<int>.of(state.gtcAlarmTimes)
      ..[weekday - 1] = normalized;
    final newState = state.copyWith(gtcAlarmTimes: times);
    emit(newState);
    return _runSave(newState.saveGtcAlarmTimes);
  }

  /// Records which imported events carry app-created alarms.
  /// Chooses whether the tests get a tab of their own.
  ///
  /// Off, the tests only exist inside the calendar, mixed in with everything
  /// else. On, they are also shown on a tab of their own and the calendar stops
  /// offering them as a category, because that is where they are read now.
  Future<void> changeGtcTestsTab(bool testsTab) {
    final newState = state.copyWith(gtcTestsTab: testsTab);
    emit(newState);
    return _runSave(newState.saveGtcTestsTab);
  }

  /// Opens or closes the tests' tab of their own, and with it where they are
  /// read.
  ///
  /// Opening the tab also turns the calendar import off, because a user who
  /// asked for a tab of their own asked for the tests to be in one place: the
  /// tab shows them in date order with their date, and the calendar would show
  /// the same tests a second time. The import can be turned back on from the
  /// same page for someone who wants both, so closing this is not a lock.
  Future<void> changeGtcTestsTabOwningCalendar(bool testsTab) async {
    if (testsTab) {
      await changeGtcImportToCalendar(false);
    }
    await changeGtcTestsTab(testsTab);
  }

  /// Remembers which tests the user excluded.
  ///
  /// Entries are compared by their upstream activity id, so an excluded test
  /// stays excluded when the schedule is fetched again.
  Future<void> changeGtcHiddenTests(List<String> activityIds) {
    final normalized = activityIds.toSet().toList(growable: false)..sort();
    final newState = state.copyWith(gtcHiddenTests: normalized);
    emit(newState);
    return _runSave(newState.saveGtcHiddenTests);
  }

  Future<void> changeGtcAlarmEventIds(List<String> eventIds) {
    final normalized = eventIds.toSet().toList(growable: false)..sort();
    final newState = state.copyWith(gtcAlarmEventIds: normalized);
    emit(newState);
    return _runSave(newState.saveGtcAlarmEventIds);
  }

  /// Chooses whether the tests tab keeps the tests that already happened.
  ///
  /// Off is the default, so the tab starts at today. Turning this on is how a
  /// user asks to look back at the timetable they already sat through.
  Future<void> changeGtcShowPastTests(bool showPastTests) {
    final newState = state.copyWith(gtcShowPastTests: showPastTests);
    emit(newState);
    return _runSave(newState.saveGtcShowPastTests);
  }

  /// Chooses whether the tests are also written into the calendar.
  ///
  /// With the tests on a tab of their own this is off by choice, so the tab is
  /// the only place they appear; turning it on puts them in the calendar as
  /// well, beside the user's own events.
  Future<void> changeGtcImportToCalendar(bool importToCalendar) {
    final newState = state.copyWith(gtcImportToCalendar: importToCalendar);
    emit(newState);
    return _runSave(newState.saveGtcImportToCalendar);
  }

  /// Enables or disables the Skola24 import.
  Future<void> changeSkola24Enabled(bool enabled) {
    final newState = state.copyWith(skola24Enabled: enabled);
    emit(newState);
    return _runSave(newState.saveSkola24Enabled);
  }

  /// Stores the school that the Skola24 import reads.
  Future<void> changeSkola24School({
    required String host,
    required String schoolName,
    required String unitGuid,
  }) {
    final newState = state.copyWith(
      skola24Host: host.trim(),
      skola24SchoolName: schoolName.trim(),
      skola24UnitGuid: unitGuid.trim(),
    );
    emit(newState);
    return _runSave(newState.saveSkola24Host).then((_) async {
      await _runSave(newState.saveSkola24SchoolName);
      await _runSave(newState.saveSkola24UnitGuid);
    });
  }

  /// Stores the school year that the Skola24 import reads.
  Future<void> changeSkola24SchoolYearGuid(String guid) {
    final newState = state.copyWith(skola24SchoolYearGuid: guid.trim());
    emit(newState);
    return _runSave(newState.saveSkola24SchoolYearGuid);
  }

  /// Selects the class whose schedule is imported.
  ///
  /// The class code is the display name of the class, which is also the last
  /// part of the class link on the school website.
  Future<void> changeSkola24ClassCode(String classCode) async {
    final normalized = canonicalSkola24ClassCode(classCode);
    if (normalized == null) {
      throw ArgumentError.value(
        classCode,
        'classCode',
        'Invalid Skola24 class code.',
      );
    }
    final newState = state.copyWith(skola24ClassCode: normalized);
    emit(newState);
    await _runSave(newState.saveSkola24ClassCode);
  }

  /// Selects the person whose schedule is imported, by their own ID.
  Future<void> changeSkola24PersonId(String personId) async {
    final normalized = personId.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(personId, 'personId', 'Must not be empty.');
    }
    final newState = state.copyWith(skola24PersonId: normalized);
    emit(newState);
    await _runSave(newState.saveSkola24PersonId);
  }

  /// Clears the personal ID, so the class schedule is used again.
  Future<void> clearSkola24PersonId() async {
    if (state.skola24PersonId.isEmpty) return;
    final newState = state.copyWith(skola24PersonId: '');
    emit(newState);
    await _runSave(newState.saveSkola24PersonId);
  }

  /// Changes the Skola24 update interval in canonical minutes.
  Future<void> changeSkola24IntervalMinutes(int minutes) {
    final newState = state.copyWith(
      skola24IntervalMinutes: GtcInterval.normalize(minutes),
    );
    emit(newState);
    return _runSave(newState.saveSkola24IntervalMinutes);
  }

  /// Stores the scope of the active Skola24 selection.
  ///
  /// The scope keys the imported calendar items and the scheduler state.
  Future<void> changeSkola24Scope(String scope) {
    final newState = state.copyWith(skola24Scope: scope.trim());
    emit(newState);
    return _runSave(newState.saveSkola24Scope);
  }

  /// Changes how many weeks ahead of the current week are imported.
  Future<void> changeSkola24WeeksAhead(int weeks) {
    final newState = state.copyWith(
      skola24WeeksAhead: _normalizedWeeks(
        weeks,
        fallback: skola24DefaultWeeksAhead,
      ),
    );
    emit(newState);
    return _runSave(newState.saveSkola24WeeksAhead);
  }

  /// Changes how many weeks behind the current week are imported.
  Future<void> changeSkola24WeeksBehind(int weeks) {
    final newState = state.copyWith(
      skola24WeeksBehind: _normalizedWeeks(
        weeks,
        fallback: skola24DefaultWeeksBehind,
      ),
    );
    emit(newState);
    return _runSave(newState.saveSkola24WeeksBehind);
  }

  /// Chooses whether lessons are also written into the main calendar.
  ///
  /// The schedule tab always shows the timetable; this only decides whether the
  /// lessons are installed as ordinary calendar items next to the user's own
  /// events.
  Future<void> changeSkola24ImportToCalendar(bool importToCalendar) {
    final newState = state.copyWith(skola24ImportToCalendar: importToCalendar);
    emit(newState);
    return _runSave(newState.saveSkola24ImportToCalendar);
  }

  /// Sets the alarm offsets used for events imported from Skola24.
  Future<void> changeSkola24AlarmOffsets(List<int> offsets) {
    final normalized = offsets.map((e) => e < 1 ? 1 : e).toList()..sort();
    final newState = state.copyWith(skola24AlarmOffsets: normalized);
    emit(newState);
    return _runSave(newState.saveSkola24AlarmOffsets);
  }

  /// Records which imported Skola24 events carry app-created alarms.
  Future<void> changeSkola24AlarmEventIds(List<String> eventIds) {
    final normalized = eventIds.toSet().toList(growable: false)..sort();
    final newState = state.copyWith(skola24AlarmEventIds: normalized);
    emit(newState);
    return _runSave(newState.saveSkola24AlarmEventIds);
  }

  /// Remembers which lessons win when they overlap another.
  ///
  /// Entries are compared by their upstream guid, so a preferred lesson stays
  /// preferred after a re-fetch even though every occurrence of it has a fresh
  /// date.
  Future<void> changeSkola24PreferredLessons(List<String> lessonGuids) {
    final normalized = lessonGuids.toSet().toList(growable: false)..sort();
    final newState = state.copyWith(skola24PreferredLessons: normalized);
    emit(newState);
    return _runSave(newState.saveSkola24PreferredLessons);
  }

  /// Chooses the lessons that raise a reminder.
  ///
  /// An empty list keeps every lesson reminding, which is the behaviour before
  /// the choice existed. Once one is named, the rest are still shown in the
  /// timetable but raise nothing, so this is how a user narrows their
  /// reminders down to the subjects they actually want to be told about.
  ///
  /// The result is sorted and de-duplicated, because the upstream guids are
  /// compared as a set.
  Future<void> changeSkola24NotifiedLessons(List<String> lessonGuids) {
    final normalized = lessonGuids.toSet().toList(growable: false)..sort();
    final newState = state.copyWith(skola24NotifiedLessons: normalized);
    emit(newState);
    return _runSave(newState.saveSkola24NotifiedLessons);
  }

  /// Replaces the saved timetable filters with unique, bounded JSON entries.
  Future<void> changeSkola24SavedFilters(List<String> filters) {
    final normalized = filters.toSet().toList(growable: false)..sort();
    if (normalized.length > maxSkola24SavedFilters) {
      normalized.removeRange(maxSkola24SavedFilters, normalized.length);
    }
    final newState = state.copyWith(skola24SavedFilters: normalized);
    emit(newState);
    return _runSave(newState.saveSkola24SavedFilters);
  }

  Future<void> changeAlarmQuietHours({
    required bool enabled,
    int? start,
    int? end,
  }) {
    final newState = state.copyWith(
      alarmQuietHoursEnabled: enabled,
      alarmQuietStart: start == null
          ? null
          : _normalizedMinuteOfDay(start, fallback: state.alarmQuietStart),
      alarmQuietEnd: end == null
          ? null
          : _normalizedMinuteOfDay(end, fallback: state.alarmQuietEnd),
    );
    emit(newState);
    return _runSave(newState.saveAlarmQuietHoursEnabled).then((_) async {
      await _runSave(newState.saveAlarmQuietStart);
      await _runSave(newState.saveAlarmQuietEnd);
    });
  }

  Future<void> changeAlarmSnoozeMinutes(int minutes) {
    final newState = state.copyWith(alarmSnoozeMinutes: minutes.clamp(1, 120));
    emit(newState);
    return _runSave(newState.saveAlarmSnoozeMinutes);
  }

  /// Chooses whether lessons keep the colour of their subject.
  Future<void> changeUseScheduleColors(bool useScheduleColors) {
    final newState = state.copyWith(useScheduleColors: useScheduleColors);
    emit(newState);
    return _runSave(newState.saveUseScheduleColors);
  }

  /// Remembers which lessons the schedule tab hides.
  ///
  /// Entries are compared by their upstream guid, so a lesson the user hid
  /// stays hidden after a re-fetch even though every occurrence of it has a
  /// fresh date. The list is stored sorted and without duplicates so that
  /// saving it twice writes the same value.
  Future<void> changeSkola24HiddenLessons(List<String> lessonGuids) {
    final normalized = lessonGuids.toSet().toList(growable: false)..sort();
    final newState = state.copyWith(skola24HiddenLessons: normalized);
    emit(newState);
    return _runSave(newState.saveSkola24HiddenLessons);
  }

  /// Sets the colour lessons are shown in when they do not keep the colour of
  /// their subject. An empty value falls back to the built-in lesson colour.
  Future<void> changeLessonColor(String color) {
    final normalized = FlowSettings._normalizedColor(color);
    final newState = state.copyWith(lessonColor: normalized);
    emit(newState);
    return _runSave(newState.saveLessonColor);
  }

  /// Sets the colour exams are shown in. An empty value falls back to the
  /// built-in exam colour.
  Future<void> changeExamColor(String color) {
    final normalized = FlowSettings._normalizedColor(color);
    final newState = state.copyWith(examColor: normalized);
    emit(newState);
    return _runSave(newState.saveExamColor);
  }

  Future<String> exportSettings() async {
    return state.toJson();
  }
}
