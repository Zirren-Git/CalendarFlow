// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'settings.dart';

class ThemeDensityMapper extends EnumMapper<ThemeDensity> {
  ThemeDensityMapper._();

  static ThemeDensityMapper? _instance;
  static ThemeDensityMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = ThemeDensityMapper._());
    }
    return _instance!;
  }

  static ThemeDensity fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  ThemeDensity decode(dynamic value) {
    switch (value) {
      case r'system':
        return ThemeDensity.system;
      case r'maximize':
        return ThemeDensity.maximize;
      case r'desktop':
        return ThemeDensity.desktop;
      case r'compact':
        return ThemeDensity.compact;
      case r'comfortable':
        return ThemeDensity.comfortable;
      case r'standard':
        return ThemeDensity.standard;
      default:
        throw MapperException.unknownEnumValue(value);
    }
  }

  @override
  dynamic encode(ThemeDensity self) {
    switch (self) {
      case ThemeDensity.system:
        return r'system';
      case ThemeDensity.maximize:
        return r'maximize';
      case ThemeDensity.desktop:
        return r'desktop';
      case ThemeDensity.compact:
        return r'compact';
      case ThemeDensity.comfortable:
        return r'comfortable';
      case ThemeDensity.standard:
        return r'standard';
    }
  }
}

extension ThemeDensityMapperExtension on ThemeDensity {
  String toValue() {
    ThemeDensityMapper.ensureInitialized();
    return MapperContainer.globals.toValue<ThemeDensity>(this) as String;
  }
}

class CalendarViewMapper extends EnumMapper<CalendarView> {
  CalendarViewMapper._();

  static CalendarViewMapper? _instance;
  static CalendarViewMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = CalendarViewMapper._());
    }
    return _instance!;
  }

  static CalendarView fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  CalendarView decode(dynamic value) {
    switch (value) {
      case r'list':
        return CalendarView.list;
      case r'day':
        return CalendarView.day;
      case r'week':
        return CalendarView.week;
      case r'month':
        return CalendarView.month;
      case r'pending':
        return CalendarView.pending;
      default:
        throw MapperException.unknownEnumValue(value);
    }
  }

  @override
  dynamic encode(CalendarView self) {
    switch (self) {
      case CalendarView.list:
        return r'list';
      case CalendarView.day:
        return r'day';
      case CalendarView.week:
        return r'week';
      case CalendarView.month:
        return r'month';
      case CalendarView.pending:
        return r'pending';
    }
  }
}

extension CalendarViewMapperExtension on CalendarView {
  String toValue() {
    CalendarViewMapper.ensureInitialized();
    return MapperContainer.globals.toValue<CalendarView>(this) as String;
  }
}

class SyncModeMapper extends EnumMapper<SyncMode> {
  SyncModeMapper._();

  static SyncModeMapper? _instance;
  static SyncModeMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = SyncModeMapper._());
    }
    return _instance!;
  }

  static SyncMode fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  SyncMode decode(dynamic value) {
    switch (value) {
      case r'always':
        return SyncMode.always;
      case r'noMobile':
        return SyncMode.noMobile;
      case r'manual':
        return SyncMode.manual;
      default:
        throw MapperException.unknownEnumValue(value);
    }
  }

  @override
  dynamic encode(SyncMode self) {
    switch (self) {
      case SyncMode.always:
        return r'always';
      case SyncMode.noMobile:
        return r'noMobile';
      case SyncMode.manual:
        return r'manual';
    }
  }
}

extension SyncModeMapperExtension on SyncMode {
  String toValue() {
    SyncModeMapper.ensureInitialized();
    return MapperContainer.globals.toValue<SyncMode>(this) as String;
  }
}

class FlowSettingsMapper extends ClassMapperBase<FlowSettings> {
  FlowSettingsMapper._();

  static FlowSettingsMapper? _instance;
  static FlowSettingsMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = FlowSettingsMapper._());
      MapperContainer.globals.useAll([ThemeModeMapper()]);
      SyncModeMapper.ensureInitialized();
      RemoteStorageMapper.ensureInitialized();
      ThemeDensityMapper.ensureInitialized();
      CalendarViewMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'FlowSettings';

  static String _$locale(FlowSettings v) => v.locale;
  static const Field<FlowSettings, String> _f$locale = Field(
    'locale',
    _$locale,
    opt: true,
    def: defaultLocale,
  );
  static ThemeMode _$themeMode(FlowSettings v) => v.themeMode;
  static const Field<FlowSettings, ThemeMode> _f$themeMode = Field(
    'themeMode',
    _$themeMode,
    opt: true,
    def: ThemeMode.system,
  );
  static bool _$nativeTitleBar(FlowSettings v) => v.nativeTitleBar;
  static const Field<FlowSettings, bool> _f$nativeTitleBar = Field(
    'nativeTitleBar',
    _$nativeTitleBar,
    opt: true,
    def: false,
  );
  static String _$design(FlowSettings v) => v.design;
  static const Field<FlowSettings, String> _f$design = Field(
    'design',
    _$design,
    opt: true,
    def: '',
  );
  static String _$customPrimary(FlowSettings v) => v.customPrimary;
  static const Field<FlowSettings, String> _f$customPrimary = Field(
    'customPrimary',
    _$customPrimary,
    opt: true,
    def: kCustomDefaultPrimaryHex,
  );
  static String _$customAccent(FlowSettings v) => v.customAccent;
  static const Field<FlowSettings, String> _f$customAccent = Field(
    'customAccent',
    _$customAccent,
    opt: true,
    def: kCustomDefaultAccentHex,
  );
  static bool _$customGradient(FlowSettings v) => v.customGradient;
  static const Field<FlowSettings, bool> _f$customGradient = Field(
    'customGradient',
    _$customGradient,
    opt: true,
    def: false,
  );
  static SyncMode _$syncMode(FlowSettings v) => v.syncMode;
  static const Field<FlowSettings, SyncMode> _f$syncMode = Field(
    'syncMode',
    _$syncMode,
    opt: true,
    def: SyncMode.noMobile,
  );
  static List<RemoteStorage> _$remotes(FlowSettings v) => v.remotes;
  static const Field<FlowSettings, List<RemoteStorage>> _f$remotes = Field(
    'remotes',
    _$remotes,
    opt: true,
    def: const [],
  );
  static int _$startOfWeek(FlowSettings v) => v.startOfWeek;
  static const Field<FlowSettings, int> _f$startOfWeek = Field(
    'startOfWeek',
    _$startOfWeek,
    opt: true,
    def: 0,
  );
  static ThemeDensity _$density(FlowSettings v) => v.density;
  static const Field<FlowSettings, ThemeDensity> _f$density = Field(
    'density',
    _$density,
    opt: true,
    def: ThemeDensity.system,
  );
  static bool _$highContrast(FlowSettings v) => v.highContrast;
  static const Field<FlowSettings, bool> _f$highContrast = Field(
    'highContrast',
    _$highContrast,
    opt: true,
    def: false,
  );
  static bool _$notificationsEnabled(FlowSettings v) => v.notificationsEnabled;
  static const Field<FlowSettings, bool> _f$notificationsEnabled = Field(
    'notificationsEnabled',
    _$notificationsEnabled,
    opt: true,
    def: true,
  );
  static CalendarView _$calendarView(FlowSettings v) => v.calendarView;
  static const Field<FlowSettings, CalendarView> _f$calendarView = Field(
    'calendarView',
    _$calendarView,
    opt: true,
    def: CalendarView.list,
  );
  static bool _$gtcEnabled(FlowSettings v) => v.gtcEnabled;
  static const Field<FlowSettings, bool> _f$gtcEnabled = Field(
    'gtcEnabled',
    _$gtcEnabled,
    opt: true,
    def: false,
  );
  static String _$gtcClassCode(FlowSettings v) => v.gtcClassCode;
  static const Field<FlowSettings, String> _f$gtcClassCode = Field(
    'gtcClassCode',
    _$gtcClassCode,
    opt: true,
    def: '',
  );
  static int _$gtcIntervalMinutes(FlowSettings v) => v.gtcIntervalMinutes;
  static const Field<FlowSettings, int> _f$gtcIntervalMinutes = Field(
    'gtcIntervalMinutes',
    _$gtcIntervalMinutes,
    opt: true,
    def: 1440,
  );
  static bool _$onboardingCompleted(FlowSettings v) => v.onboardingCompleted;
  static const Field<FlowSettings, bool> _f$onboardingCompleted = Field(
    'onboardingCompleted',
    _$onboardingCompleted,
    opt: true,
    def: false,
  );
  static List<int> _$gtcAlarmOffsets(FlowSettings v) => v.gtcAlarmOffsets;
  static const Field<FlowSettings, List<int>> _f$gtcAlarmOffsets = Field(
    'gtcAlarmOffsets',
    _$gtcAlarmOffsets,
    opt: true,
    def: const [10],
  );
  static List<int> _$gtcAlarmTimes(FlowSettings v) => v.gtcAlarmTimes;
  static const Field<FlowSettings, List<int>> _f$gtcAlarmTimes = Field(
    'gtcAlarmTimes',
    _$gtcAlarmTimes,
    opt: true,
    def: const [
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
      defaultGtcAlarmTime,
    ],
  );
  static List<String> _$gtcAlarmEventIds(FlowSettings v) => v.gtcAlarmEventIds;
  static const Field<FlowSettings, List<String>> _f$gtcAlarmEventIds = Field(
    'gtcAlarmEventIds',
    _$gtcAlarmEventIds,
    opt: true,
    def: const [],
  );
  static bool _$gtcTestsTab(FlowSettings v) => v.gtcTestsTab;
  static const Field<FlowSettings, bool> _f$gtcTestsTab = Field(
    'gtcTestsTab',
    _$gtcTestsTab,
    opt: true,
    def: false,
  );
  static List<String> _$gtcHiddenTests(FlowSettings v) => v.gtcHiddenTests;
  static const Field<FlowSettings, List<String>> _f$gtcHiddenTests = Field(
    'gtcHiddenTests',
    _$gtcHiddenTests,
    opt: true,
    def: const [],
  );
  static bool _$gtcImportToCalendar(FlowSettings v) => v.gtcImportToCalendar;
  static const Field<FlowSettings, bool> _f$gtcImportToCalendar = Field(
    'gtcImportToCalendar',
    _$gtcImportToCalendar,
    opt: true,
    def: true,
  );
  static bool _$gtcShowPastTests(FlowSettings v) => v.gtcShowPastTests;
  static const Field<FlowSettings, bool> _f$gtcShowPastTests = Field(
    'gtcShowPastTests',
    _$gtcShowPastTests,
    opt: true,
    def: false,
  );
  static bool _$skola24Enabled(FlowSettings v) => v.skola24Enabled;
  static const Field<FlowSettings, bool> _f$skola24Enabled = Field(
    'skola24Enabled',
    _$skola24Enabled,
    opt: true,
    def: false,
  );
  static String _$skola24Host(FlowSettings v) => v.skola24Host;
  static const Field<FlowSettings, String> _f$skola24Host = Field(
    'skola24Host',
    _$skola24Host,
    opt: true,
    def: '',
  );
  static String _$skola24SchoolName(FlowSettings v) => v.skola24SchoolName;
  static const Field<FlowSettings, String> _f$skola24SchoolName = Field(
    'skola24SchoolName',
    _$skola24SchoolName,
    opt: true,
    def: '',
  );
  static String _$skola24UnitGuid(FlowSettings v) => v.skola24UnitGuid;
  static const Field<FlowSettings, String> _f$skola24UnitGuid = Field(
    'skola24UnitGuid',
    _$skola24UnitGuid,
    opt: true,
    def: '',
  );
  static String _$skola24SchoolYearGuid(FlowSettings v) =>
      v.skola24SchoolYearGuid;
  static const Field<FlowSettings, String> _f$skola24SchoolYearGuid = Field(
    'skola24SchoolYearGuid',
    _$skola24SchoolYearGuid,
    opt: true,
    def: '',
  );
  static String _$skola24ClassCode(FlowSettings v) => v.skola24ClassCode;
  static const Field<FlowSettings, String> _f$skola24ClassCode = Field(
    'skola24ClassCode',
    _$skola24ClassCode,
    opt: true,
    def: '',
  );
  static String _$skola24PersonId(FlowSettings v) => v.skola24PersonId;
  static const Field<FlowSettings, String> _f$skola24PersonId = Field(
    'skola24PersonId',
    _$skola24PersonId,
    opt: true,
    def: '',
  );
  static int _$skola24IntervalMinutes(FlowSettings v) =>
      v.skola24IntervalMinutes;
  static const Field<FlowSettings, int> _f$skola24IntervalMinutes = Field(
    'skola24IntervalMinutes',
    _$skola24IntervalMinutes,
    opt: true,
    def: 1440,
  );
  static String _$skola24Scope(FlowSettings v) => v.skola24Scope;
  static const Field<FlowSettings, String> _f$skola24Scope = Field(
    'skola24Scope',
    _$skola24Scope,
    opt: true,
    def: '',
  );
  static int _$skola24WeeksAhead(FlowSettings v) => v.skola24WeeksAhead;
  static const Field<FlowSettings, int> _f$skola24WeeksAhead = Field(
    'skola24WeeksAhead',
    _$skola24WeeksAhead,
    opt: true,
    def: skola24DefaultWeeksAhead,
  );
  static int _$skola24WeeksBehind(FlowSettings v) => v.skola24WeeksBehind;
  static const Field<FlowSettings, int> _f$skola24WeeksBehind = Field(
    'skola24WeeksBehind',
    _$skola24WeeksBehind,
    opt: true,
    def: skola24DefaultWeeksBehind,
  );
  static bool _$skola24ImportToCalendar(FlowSettings v) =>
      v.skola24ImportToCalendar;
  static const Field<FlowSettings, bool> _f$skola24ImportToCalendar = Field(
    'skola24ImportToCalendar',
    _$skola24ImportToCalendar,
    opt: true,
    def: true,
  );
  static List<int> _$skola24AlarmOffsets(FlowSettings v) =>
      v.skola24AlarmOffsets;
  static const Field<FlowSettings, List<int>> _f$skola24AlarmOffsets = Field(
    'skola24AlarmOffsets',
    _$skola24AlarmOffsets,
    opt: true,
    def: const [10],
  );
  static List<String> _$skola24AlarmEventIds(FlowSettings v) =>
      v.skola24AlarmEventIds;
  static const Field<FlowSettings, List<String>> _f$skola24AlarmEventIds =
      Field(
        'skola24AlarmEventIds',
        _$skola24AlarmEventIds,
        opt: true,
        def: const [],
      );
  static List<String> _$skola24HiddenLessons(FlowSettings v) =>
      v.skola24HiddenLessons;
  static const Field<FlowSettings, List<String>> _f$skola24HiddenLessons =
      Field(
        'skola24HiddenLessons',
        _$skola24HiddenLessons,
        opt: true,
        def: const [],
      );
  static List<String> _$skola24PreferredLessons(FlowSettings v) =>
      v.skola24PreferredLessons;
  static const Field<FlowSettings, List<String>> _f$skola24PreferredLessons =
      Field(
        'skola24PreferredLessons',
        _$skola24PreferredLessons,
        opt: true,
        def: const [],
      );
  static List<String> _$skola24NotifiedLessons(FlowSettings v) =>
      v.skola24NotifiedLessons;
  static const Field<FlowSettings, List<String>> _f$skola24NotifiedLessons =
      Field(
        'skola24NotifiedLessons',
        _$skola24NotifiedLessons,
        opt: true,
        def: const [],
      );
  static List<String> _$skola24SavedFilters(FlowSettings v) =>
      v.skola24SavedFilters;
  static const Field<FlowSettings, List<String>> _f$skola24SavedFilters = Field(
    'skola24SavedFilters',
    _$skola24SavedFilters,
    opt: true,
    def: const [],
  );
  static bool _$alarmQuietHoursEnabled(FlowSettings v) =>
      v.alarmQuietHoursEnabled;
  static const Field<FlowSettings, bool> _f$alarmQuietHoursEnabled = Field(
    'alarmQuietHoursEnabled',
    _$alarmQuietHoursEnabled,
    opt: true,
    def: false,
  );
  static int _$alarmQuietStart(FlowSettings v) => v.alarmQuietStart;
  static const Field<FlowSettings, int> _f$alarmQuietStart = Field(
    'alarmQuietStart',
    _$alarmQuietStart,
    opt: true,
    def: 22 * 60,
  );
  static int _$alarmQuietEnd(FlowSettings v) => v.alarmQuietEnd;
  static const Field<FlowSettings, int> _f$alarmQuietEnd = Field(
    'alarmQuietEnd',
    _$alarmQuietEnd,
    opt: true,
    def: 7 * 60,
  );
  static int _$alarmSnoozeMinutes(FlowSettings v) => v.alarmSnoozeMinutes;
  static const Field<FlowSettings, int> _f$alarmSnoozeMinutes = Field(
    'alarmSnoozeMinutes',
    _$alarmSnoozeMinutes,
    opt: true,
    def: 10,
  );
  static bool _$useScheduleColors(FlowSettings v) => v.useScheduleColors;
  static const Field<FlowSettings, bool> _f$useScheduleColors = Field(
    'useScheduleColors',
    _$useScheduleColors,
    opt: true,
    def: true,
  );
  static String _$lessonColor(FlowSettings v) => v.lessonColor;
  static const Field<FlowSettings, String> _f$lessonColor = Field(
    'lessonColor',
    _$lessonColor,
    opt: true,
    def: '',
  );
  static String _$examColor(FlowSettings v) => v.examColor;
  static const Field<FlowSettings, String> _f$examColor = Field(
    'examColor',
    _$examColor,
    opt: true,
    def: '',
  );

  @override
  final MappableFields<FlowSettings> fields = const {
    #locale: _f$locale,
    #themeMode: _f$themeMode,
    #nativeTitleBar: _f$nativeTitleBar,
    #design: _f$design,
    #customPrimary: _f$customPrimary,
    #customAccent: _f$customAccent,
    #customGradient: _f$customGradient,
    #syncMode: _f$syncMode,
    #remotes: _f$remotes,
    #startOfWeek: _f$startOfWeek,
    #density: _f$density,
    #highContrast: _f$highContrast,
    #notificationsEnabled: _f$notificationsEnabled,
    #calendarView: _f$calendarView,
    #gtcEnabled: _f$gtcEnabled,
    #gtcClassCode: _f$gtcClassCode,
    #gtcIntervalMinutes: _f$gtcIntervalMinutes,
    #onboardingCompleted: _f$onboardingCompleted,
    #gtcAlarmOffsets: _f$gtcAlarmOffsets,
    #gtcAlarmTimes: _f$gtcAlarmTimes,
    #gtcAlarmEventIds: _f$gtcAlarmEventIds,
    #gtcTestsTab: _f$gtcTestsTab,
    #gtcHiddenTests: _f$gtcHiddenTests,
    #gtcImportToCalendar: _f$gtcImportToCalendar,
    #gtcShowPastTests: _f$gtcShowPastTests,
    #skola24Enabled: _f$skola24Enabled,
    #skola24Host: _f$skola24Host,
    #skola24SchoolName: _f$skola24SchoolName,
    #skola24UnitGuid: _f$skola24UnitGuid,
    #skola24SchoolYearGuid: _f$skola24SchoolYearGuid,
    #skola24ClassCode: _f$skola24ClassCode,
    #skola24PersonId: _f$skola24PersonId,
    #skola24IntervalMinutes: _f$skola24IntervalMinutes,
    #skola24Scope: _f$skola24Scope,
    #skola24WeeksAhead: _f$skola24WeeksAhead,
    #skola24WeeksBehind: _f$skola24WeeksBehind,
    #skola24ImportToCalendar: _f$skola24ImportToCalendar,
    #skola24AlarmOffsets: _f$skola24AlarmOffsets,
    #skola24AlarmEventIds: _f$skola24AlarmEventIds,
    #skola24HiddenLessons: _f$skola24HiddenLessons,
    #skola24PreferredLessons: _f$skola24PreferredLessons,
    #skola24NotifiedLessons: _f$skola24NotifiedLessons,
    #skola24SavedFilters: _f$skola24SavedFilters,
    #alarmQuietHoursEnabled: _f$alarmQuietHoursEnabled,
    #alarmQuietStart: _f$alarmQuietStart,
    #alarmQuietEnd: _f$alarmQuietEnd,
    #alarmSnoozeMinutes: _f$alarmSnoozeMinutes,
    #useScheduleColors: _f$useScheduleColors,
    #lessonColor: _f$lessonColor,
    #examColor: _f$examColor,
  };

  static FlowSettings _instantiate(DecodingData data) {
    return FlowSettings(
      locale: data.dec(_f$locale),
      themeMode: data.dec(_f$themeMode),
      nativeTitleBar: data.dec(_f$nativeTitleBar),
      design: data.dec(_f$design),
      customPrimary: data.dec(_f$customPrimary),
      customAccent: data.dec(_f$customAccent),
      customGradient: data.dec(_f$customGradient),
      syncMode: data.dec(_f$syncMode),
      remotes: data.dec(_f$remotes),
      startOfWeek: data.dec(_f$startOfWeek),
      density: data.dec(_f$density),
      highContrast: data.dec(_f$highContrast),
      notificationsEnabled: data.dec(_f$notificationsEnabled),
      calendarView: data.dec(_f$calendarView),
      gtcEnabled: data.dec(_f$gtcEnabled),
      gtcClassCode: data.dec(_f$gtcClassCode),
      gtcIntervalMinutes: data.dec(_f$gtcIntervalMinutes),
      onboardingCompleted: data.dec(_f$onboardingCompleted),
      gtcAlarmOffsets: data.dec(_f$gtcAlarmOffsets),
      gtcAlarmTimes: data.dec(_f$gtcAlarmTimes),
      gtcAlarmEventIds: data.dec(_f$gtcAlarmEventIds),
      gtcTestsTab: data.dec(_f$gtcTestsTab),
      gtcHiddenTests: data.dec(_f$gtcHiddenTests),
      gtcImportToCalendar: data.dec(_f$gtcImportToCalendar),
      gtcShowPastTests: data.dec(_f$gtcShowPastTests),
      skola24Enabled: data.dec(_f$skola24Enabled),
      skola24Host: data.dec(_f$skola24Host),
      skola24SchoolName: data.dec(_f$skola24SchoolName),
      skola24UnitGuid: data.dec(_f$skola24UnitGuid),
      skola24SchoolYearGuid: data.dec(_f$skola24SchoolYearGuid),
      skola24ClassCode: data.dec(_f$skola24ClassCode),
      skola24PersonId: data.dec(_f$skola24PersonId),
      skola24IntervalMinutes: data.dec(_f$skola24IntervalMinutes),
      skola24Scope: data.dec(_f$skola24Scope),
      skola24WeeksAhead: data.dec(_f$skola24WeeksAhead),
      skola24WeeksBehind: data.dec(_f$skola24WeeksBehind),
      skola24ImportToCalendar: data.dec(_f$skola24ImportToCalendar),
      skola24AlarmOffsets: data.dec(_f$skola24AlarmOffsets),
      skola24AlarmEventIds: data.dec(_f$skola24AlarmEventIds),
      skola24HiddenLessons: data.dec(_f$skola24HiddenLessons),
      skola24PreferredLessons: data.dec(_f$skola24PreferredLessons),
      skola24NotifiedLessons: data.dec(_f$skola24NotifiedLessons),
      skola24SavedFilters: data.dec(_f$skola24SavedFilters),
      alarmQuietHoursEnabled: data.dec(_f$alarmQuietHoursEnabled),
      alarmQuietStart: data.dec(_f$alarmQuietStart),
      alarmQuietEnd: data.dec(_f$alarmQuietEnd),
      alarmSnoozeMinutes: data.dec(_f$alarmSnoozeMinutes),
      useScheduleColors: data.dec(_f$useScheduleColors),
      lessonColor: data.dec(_f$lessonColor),
      examColor: data.dec(_f$examColor),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static FlowSettings fromMap(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<FlowSettings>(map);
  }

  static FlowSettings fromJson(String json) {
    return ensureInitialized().decodeJson<FlowSettings>(json);
  }
}

mixin FlowSettingsMappable {
  String toJson() {
    return FlowSettingsMapper.ensureInitialized().encodeJson<FlowSettings>(
      this as FlowSettings,
    );
  }

  Map<String, dynamic> toMap() {
    return FlowSettingsMapper.ensureInitialized().encodeMap<FlowSettings>(
      this as FlowSettings,
    );
  }

  FlowSettingsCopyWith<FlowSettings, FlowSettings, FlowSettings> get copyWith =>
      _FlowSettingsCopyWithImpl<FlowSettings, FlowSettings>(
        this as FlowSettings,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return FlowSettingsMapper.ensureInitialized().stringifyValue(
      this as FlowSettings,
    );
  }

  @override
  bool operator ==(Object other) {
    return FlowSettingsMapper.ensureInitialized().equalsValue(
      this as FlowSettings,
      other,
    );
  }

  @override
  int get hashCode {
    return FlowSettingsMapper.ensureInitialized().hashValue(
      this as FlowSettings,
    );
  }
}

extension FlowSettingsValueCopy<$R, $Out>
    on ObjectCopyWith<$R, FlowSettings, $Out> {
  FlowSettingsCopyWith<$R, FlowSettings, $Out> get $asFlowSettings =>
      $base.as((v, t, t2) => _FlowSettingsCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class FlowSettingsCopyWith<$R, $In extends FlowSettings, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<
    $R,
    RemoteStorage,
    RemoteStorageCopyWith<$R, RemoteStorage, RemoteStorage>
  >
  get remotes;
  ListCopyWith<$R, int, ObjectCopyWith<$R, int, int>> get gtcAlarmOffsets;
  ListCopyWith<$R, int, ObjectCopyWith<$R, int, int>> get gtcAlarmTimes;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get gtcAlarmEventIds;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get gtcHiddenTests;
  ListCopyWith<$R, int, ObjectCopyWith<$R, int, int>> get skola24AlarmOffsets;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24AlarmEventIds;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24HiddenLessons;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24PreferredLessons;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24NotifiedLessons;
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24SavedFilters;
  $R call({
    String? locale,
    ThemeMode? themeMode,
    bool? nativeTitleBar,
    String? design,
    String? customPrimary,
    String? customAccent,
    bool? customGradient,
    SyncMode? syncMode,
    List<RemoteStorage>? remotes,
    int? startOfWeek,
    ThemeDensity? density,
    bool? highContrast,
    bool? notificationsEnabled,
    CalendarView? calendarView,
    bool? gtcEnabled,
    String? gtcClassCode,
    int? gtcIntervalMinutes,
    bool? onboardingCompleted,
    List<int>? gtcAlarmOffsets,
    List<int>? gtcAlarmTimes,
    List<String>? gtcAlarmEventIds,
    bool? gtcTestsTab,
    List<String>? gtcHiddenTests,
    bool? gtcImportToCalendar,
    bool? gtcShowPastTests,
    bool? skola24Enabled,
    String? skola24Host,
    String? skola24SchoolName,
    String? skola24UnitGuid,
    String? skola24SchoolYearGuid,
    String? skola24ClassCode,
    String? skola24PersonId,
    int? skola24IntervalMinutes,
    String? skola24Scope,
    int? skola24WeeksAhead,
    int? skola24WeeksBehind,
    bool? skola24ImportToCalendar,
    List<int>? skola24AlarmOffsets,
    List<String>? skola24AlarmEventIds,
    List<String>? skola24HiddenLessons,
    List<String>? skola24PreferredLessons,
    List<String>? skola24NotifiedLessons,
    List<String>? skola24SavedFilters,
    bool? alarmQuietHoursEnabled,
    int? alarmQuietStart,
    int? alarmQuietEnd,
    int? alarmSnoozeMinutes,
    bool? useScheduleColors,
    String? lessonColor,
    String? examColor,
  });
  FlowSettingsCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _FlowSettingsCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, FlowSettings, $Out>
    implements FlowSettingsCopyWith<$R, FlowSettings, $Out> {
  _FlowSettingsCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<FlowSettings> $mapper =
      FlowSettingsMapper.ensureInitialized();
  @override
  ListCopyWith<
    $R,
    RemoteStorage,
    RemoteStorageCopyWith<$R, RemoteStorage, RemoteStorage>
  >
  get remotes => ListCopyWith(
    $value.remotes,
    (v, t) => v.copyWith.$chain(t),
    (v) => call(remotes: v),
  );
  @override
  ListCopyWith<$R, int, ObjectCopyWith<$R, int, int>> get gtcAlarmOffsets =>
      ListCopyWith(
        $value.gtcAlarmOffsets,
        (v, t) => ObjectCopyWith(v, $identity, t),
        (v) => call(gtcAlarmOffsets: v),
      );
  @override
  ListCopyWith<$R, int, ObjectCopyWith<$R, int, int>> get gtcAlarmTimes =>
      ListCopyWith(
        $value.gtcAlarmTimes,
        (v, t) => ObjectCopyWith(v, $identity, t),
        (v) => call(gtcAlarmTimes: v),
      );
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get gtcAlarmEventIds => ListCopyWith(
    $value.gtcAlarmEventIds,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(gtcAlarmEventIds: v),
  );
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get gtcHiddenTests => ListCopyWith(
    $value.gtcHiddenTests,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(gtcHiddenTests: v),
  );
  @override
  ListCopyWith<$R, int, ObjectCopyWith<$R, int, int>> get skola24AlarmOffsets =>
      ListCopyWith(
        $value.skola24AlarmOffsets,
        (v, t) => ObjectCopyWith(v, $identity, t),
        (v) => call(skola24AlarmOffsets: v),
      );
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24AlarmEventIds => ListCopyWith(
    $value.skola24AlarmEventIds,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(skola24AlarmEventIds: v),
  );
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24HiddenLessons => ListCopyWith(
    $value.skola24HiddenLessons,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(skola24HiddenLessons: v),
  );
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24PreferredLessons => ListCopyWith(
    $value.skola24PreferredLessons,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(skola24PreferredLessons: v),
  );
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24NotifiedLessons => ListCopyWith(
    $value.skola24NotifiedLessons,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(skola24NotifiedLessons: v),
  );
  @override
  ListCopyWith<$R, String, ObjectCopyWith<$R, String, String>>
  get skola24SavedFilters => ListCopyWith(
    $value.skola24SavedFilters,
    (v, t) => ObjectCopyWith(v, $identity, t),
    (v) => call(skola24SavedFilters: v),
  );
  @override
  $R call({
    String? locale,
    ThemeMode? themeMode,
    bool? nativeTitleBar,
    String? design,
    String? customPrimary,
    String? customAccent,
    bool? customGradient,
    SyncMode? syncMode,
    List<RemoteStorage>? remotes,
    int? startOfWeek,
    ThemeDensity? density,
    bool? highContrast,
    bool? notificationsEnabled,
    CalendarView? calendarView,
    bool? gtcEnabled,
    String? gtcClassCode,
    int? gtcIntervalMinutes,
    bool? onboardingCompleted,
    List<int>? gtcAlarmOffsets,
    List<int>? gtcAlarmTimes,
    List<String>? gtcAlarmEventIds,
    bool? gtcTestsTab,
    List<String>? gtcHiddenTests,
    bool? gtcImportToCalendar,
    bool? gtcShowPastTests,
    bool? skola24Enabled,
    String? skola24Host,
    String? skola24SchoolName,
    String? skola24UnitGuid,
    String? skola24SchoolYearGuid,
    String? skola24ClassCode,
    String? skola24PersonId,
    int? skola24IntervalMinutes,
    String? skola24Scope,
    int? skola24WeeksAhead,
    int? skola24WeeksBehind,
    bool? skola24ImportToCalendar,
    List<int>? skola24AlarmOffsets,
    List<String>? skola24AlarmEventIds,
    List<String>? skola24HiddenLessons,
    List<String>? skola24PreferredLessons,
    List<String>? skola24NotifiedLessons,
    List<String>? skola24SavedFilters,
    bool? alarmQuietHoursEnabled,
    int? alarmQuietStart,
    int? alarmQuietEnd,
    int? alarmSnoozeMinutes,
    bool? useScheduleColors,
    String? lessonColor,
    String? examColor,
  }) => $apply(
    FieldCopyWithData({
      if (locale != null) #locale: locale,
      if (themeMode != null) #themeMode: themeMode,
      if (nativeTitleBar != null) #nativeTitleBar: nativeTitleBar,
      if (design != null) #design: design,
      if (customPrimary != null) #customPrimary: customPrimary,
      if (customAccent != null) #customAccent: customAccent,
      if (customGradient != null) #customGradient: customGradient,
      if (syncMode != null) #syncMode: syncMode,
      if (remotes != null) #remotes: remotes,
      if (startOfWeek != null) #startOfWeek: startOfWeek,
      if (density != null) #density: density,
      if (highContrast != null) #highContrast: highContrast,
      if (notificationsEnabled != null)
        #notificationsEnabled: notificationsEnabled,
      if (calendarView != null) #calendarView: calendarView,
      if (gtcEnabled != null) #gtcEnabled: gtcEnabled,
      if (gtcClassCode != null) #gtcClassCode: gtcClassCode,
      if (gtcIntervalMinutes != null) #gtcIntervalMinutes: gtcIntervalMinutes,
      if (onboardingCompleted != null)
        #onboardingCompleted: onboardingCompleted,
      if (gtcAlarmOffsets != null) #gtcAlarmOffsets: gtcAlarmOffsets,
      if (gtcAlarmTimes != null) #gtcAlarmTimes: gtcAlarmTimes,
      if (gtcAlarmEventIds != null) #gtcAlarmEventIds: gtcAlarmEventIds,
      if (gtcTestsTab != null) #gtcTestsTab: gtcTestsTab,
      if (gtcHiddenTests != null) #gtcHiddenTests: gtcHiddenTests,
      if (gtcImportToCalendar != null)
        #gtcImportToCalendar: gtcImportToCalendar,
      if (gtcShowPastTests != null) #gtcShowPastTests: gtcShowPastTests,
      if (skola24Enabled != null) #skola24Enabled: skola24Enabled,
      if (skola24Host != null) #skola24Host: skola24Host,
      if (skola24SchoolName != null) #skola24SchoolName: skola24SchoolName,
      if (skola24UnitGuid != null) #skola24UnitGuid: skola24UnitGuid,
      if (skola24SchoolYearGuid != null)
        #skola24SchoolYearGuid: skola24SchoolYearGuid,
      if (skola24ClassCode != null) #skola24ClassCode: skola24ClassCode,
      if (skola24PersonId != null) #skola24PersonId: skola24PersonId,
      if (skola24IntervalMinutes != null)
        #skola24IntervalMinutes: skola24IntervalMinutes,
      if (skola24Scope != null) #skola24Scope: skola24Scope,
      if (skola24WeeksAhead != null) #skola24WeeksAhead: skola24WeeksAhead,
      if (skola24WeeksBehind != null) #skola24WeeksBehind: skola24WeeksBehind,
      if (skola24ImportToCalendar != null)
        #skola24ImportToCalendar: skola24ImportToCalendar,
      if (skola24AlarmOffsets != null)
        #skola24AlarmOffsets: skola24AlarmOffsets,
      if (skola24AlarmEventIds != null)
        #skola24AlarmEventIds: skola24AlarmEventIds,
      if (skola24HiddenLessons != null)
        #skola24HiddenLessons: skola24HiddenLessons,
      if (skola24PreferredLessons != null)
        #skola24PreferredLessons: skola24PreferredLessons,
      if (skola24NotifiedLessons != null)
        #skola24NotifiedLessons: skola24NotifiedLessons,
      if (skola24SavedFilters != null)
        #skola24SavedFilters: skola24SavedFilters,
      if (alarmQuietHoursEnabled != null)
        #alarmQuietHoursEnabled: alarmQuietHoursEnabled,
      if (alarmQuietStart != null) #alarmQuietStart: alarmQuietStart,
      if (alarmQuietEnd != null) #alarmQuietEnd: alarmQuietEnd,
      if (alarmSnoozeMinutes != null) #alarmSnoozeMinutes: alarmSnoozeMinutes,
      if (useScheduleColors != null) #useScheduleColors: useScheduleColors,
      if (lessonColor != null) #lessonColor: lessonColor,
      if (examColor != null) #examColor: examColor,
    }),
  );
  @override
  FlowSettings $make(CopyWithData data) => FlowSettings(
    locale: data.get(#locale, or: $value.locale),
    themeMode: data.get(#themeMode, or: $value.themeMode),
    nativeTitleBar: data.get(#nativeTitleBar, or: $value.nativeTitleBar),
    design: data.get(#design, or: $value.design),
    customPrimary: data.get(#customPrimary, or: $value.customPrimary),
    customAccent: data.get(#customAccent, or: $value.customAccent),
    customGradient: data.get(#customGradient, or: $value.customGradient),
    syncMode: data.get(#syncMode, or: $value.syncMode),
    remotes: data.get(#remotes, or: $value.remotes),
    startOfWeek: data.get(#startOfWeek, or: $value.startOfWeek),
    density: data.get(#density, or: $value.density),
    highContrast: data.get(#highContrast, or: $value.highContrast),
    notificationsEnabled: data.get(
      #notificationsEnabled,
      or: $value.notificationsEnabled,
    ),
    calendarView: data.get(#calendarView, or: $value.calendarView),
    gtcEnabled: data.get(#gtcEnabled, or: $value.gtcEnabled),
    gtcClassCode: data.get(#gtcClassCode, or: $value.gtcClassCode),
    gtcIntervalMinutes: data.get(
      #gtcIntervalMinutes,
      or: $value.gtcIntervalMinutes,
    ),
    onboardingCompleted: data.get(
      #onboardingCompleted,
      or: $value.onboardingCompleted,
    ),
    gtcAlarmOffsets: data.get(#gtcAlarmOffsets, or: $value.gtcAlarmOffsets),
    gtcAlarmTimes: data.get(#gtcAlarmTimes, or: $value.gtcAlarmTimes),
    gtcAlarmEventIds: data.get(#gtcAlarmEventIds, or: $value.gtcAlarmEventIds),
    gtcTestsTab: data.get(#gtcTestsTab, or: $value.gtcTestsTab),
    gtcHiddenTests: data.get(#gtcHiddenTests, or: $value.gtcHiddenTests),
    gtcImportToCalendar: data.get(
      #gtcImportToCalendar,
      or: $value.gtcImportToCalendar,
    ),
    gtcShowPastTests: data.get(#gtcShowPastTests, or: $value.gtcShowPastTests),
    skola24Enabled: data.get(#skola24Enabled, or: $value.skola24Enabled),
    skola24Host: data.get(#skola24Host, or: $value.skola24Host),
    skola24SchoolName: data.get(
      #skola24SchoolName,
      or: $value.skola24SchoolName,
    ),
    skola24UnitGuid: data.get(#skola24UnitGuid, or: $value.skola24UnitGuid),
    skola24SchoolYearGuid: data.get(
      #skola24SchoolYearGuid,
      or: $value.skola24SchoolYearGuid,
    ),
    skola24ClassCode: data.get(#skola24ClassCode, or: $value.skola24ClassCode),
    skola24PersonId: data.get(#skola24PersonId, or: $value.skola24PersonId),
    skola24IntervalMinutes: data.get(
      #skola24IntervalMinutes,
      or: $value.skola24IntervalMinutes,
    ),
    skola24Scope: data.get(#skola24Scope, or: $value.skola24Scope),
    skola24WeeksAhead: data.get(
      #skola24WeeksAhead,
      or: $value.skola24WeeksAhead,
    ),
    skola24WeeksBehind: data.get(
      #skola24WeeksBehind,
      or: $value.skola24WeeksBehind,
    ),
    skola24ImportToCalendar: data.get(
      #skola24ImportToCalendar,
      or: $value.skola24ImportToCalendar,
    ),
    skola24AlarmOffsets: data.get(
      #skola24AlarmOffsets,
      or: $value.skola24AlarmOffsets,
    ),
    skola24AlarmEventIds: data.get(
      #skola24AlarmEventIds,
      or: $value.skola24AlarmEventIds,
    ),
    skola24HiddenLessons: data.get(
      #skola24HiddenLessons,
      or: $value.skola24HiddenLessons,
    ),
    skola24PreferredLessons: data.get(
      #skola24PreferredLessons,
      or: $value.skola24PreferredLessons,
    ),
    skola24NotifiedLessons: data.get(
      #skola24NotifiedLessons,
      or: $value.skola24NotifiedLessons,
    ),
    skola24SavedFilters: data.get(
      #skola24SavedFilters,
      or: $value.skola24SavedFilters,
    ),
    alarmQuietHoursEnabled: data.get(
      #alarmQuietHoursEnabled,
      or: $value.alarmQuietHoursEnabled,
    ),
    alarmQuietStart: data.get(#alarmQuietStart, or: $value.alarmQuietStart),
    alarmQuietEnd: data.get(#alarmQuietEnd, or: $value.alarmQuietEnd),
    alarmSnoozeMinutes: data.get(
      #alarmSnoozeMinutes,
      or: $value.alarmSnoozeMinutes,
    ),
    useScheduleColors: data.get(
      #useScheduleColors,
      or: $value.useScheduleColors,
    ),
    lessonColor: data.get(#lessonColor, or: $value.lessonColor),
    examColor: data.get(#examColor, or: $value.examColor),
  );

  @override
  FlowSettingsCopyWith<$R2, FlowSettings, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _FlowSettingsCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

