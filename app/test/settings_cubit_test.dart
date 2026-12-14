import 'package:flow/api/storage/remote/model.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/models/skola24_filter.dart';
import 'package:flow_api/helpers/setup.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setupAPI();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('setting changes survive cubit recreation', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    await cubit.changeThemeMode(ThemeMode.dark);
    await cubit.changeLocale('de');
    await cubit.changeSyncMode(SyncMode.manual);
    await cubit.changeStartOfWeek(DateTime.monday);
    await cubit.changeCalendarView(CalendarView.week);
    await cubit.close();

    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    expect(restored.state.themeMode, ThemeMode.dark);
    expect(restored.state.locale, 'de');
    expect(restored.state.syncMode, SyncMode.manual);
    expect(restored.state.startOfWeek, DateTime.monday);
    expect(restored.state.calendarView, CalendarView.week);
  });

  test('GTC settings survive cubit recreation', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    expect(cubit.state.gtcEnabled, isFalse);
    expect(cubit.state.gtcClassCode, isEmpty);
    expect(cubit.state.gtcIntervalMinutes, 1440);

    await cubit.changeGtcEnabled(true);
    await cubit.changeGtcClassCode('T1b');
    await cubit.changeGtcIntervalMinutes(90);
    await cubit.close();

    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    expect(restored.state.gtcEnabled, isTrue);
    expect(restored.state.gtcClassCode, 'T1b');
    expect(restored.state.gtcIntervalMinutes, 90);
  });

  test('persisted and imported GTC settings are normalized', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'gtcClassCode': '  Söder  ',
      'gtcIntervalMinutes': 1,
    });
    final cubit = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(cubit.close);

    expect(cubit.state.gtcClassCode, 'Söder');
    expect(cubit.state.gtcIntervalMinutes, 60);

    await cubit.importSettings(
      const FlowSettings(
        gtcClassCode: '  T1b  ',
        gtcIntervalMinutes: 0,
      ).toJson(),
    );
    expect(cubit.state.gtcClassCode, 'T1b');
    expect(cubit.state.gtcIntervalMinutes, 60);

    await cubit.importSettings(
      const FlowSettings(gtcClassCode: '../T1b').toJson(),
    );
    expect(cubit.state.gtcClassCode, isEmpty);
    await expectLater(
      cubit.changeGtcClassCode('../T1b'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('GTC interval is normalized to the supported range', () async {
    final cubit = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(cubit.close);

    await cubit.changeGtcIntervalMinutes(0);
    expect(cubit.state.gtcIntervalMinutes, 60);

    await cubit.changeGtcIntervalMinutes(10 * 365 * 24 * 60);
    expect(cubit.state.gtcIntervalMinutes, 365 * 24 * 60);
  });

  test('settings import preserves locally stored remote accounts', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);
    addTearDown(cubit.close);
    const remote = CalDavStorage(
      name: 'Work',
      url: 'https://calendar.example.test/user/',
      username: 'flow',
    );
    await cubit.addStorage(remote);

    final imported = const FlowSettings(
      locale: 'fr',
      themeMode: ThemeMode.light,
      calendarView: CalendarView.month,
    );
    await cubit.importSettings(imported.toJson());

    expect(cubit.state.locale, 'fr');
    expect(cubit.state.themeMode, ThemeMode.light);
    expect(cubit.state.calendarView, CalendarView.month);
    expect(cubit.state.remotes, [remote]);

    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    expect(restored.state.remotes, [remote]);
    expect(restored.state.remotes.single.displayName, 'Work');
    expect(
      remote.identifier,
      const CalDavStorage(
        url: 'https://calendar.example.test/user/',
        username: 'flow',
      ).identifier,
    );
    final legacy = RemoteStorageMapper.fromMap({
      'type': 'ical',
      'url': 'https://example.com',
      'username': '',
    });
    expect(legacy.name, isEmpty);
    expect(legacy.displayName, 'example.com');
  });

  test('category colour settings survive cubit recreation', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    // Lessons keep the colour of their subject by default.
    expect(cubit.state.useScheduleColors, isTrue);
    expect(cubit.state.lessonColor, isEmpty);
    expect(cubit.state.examColor, isEmpty);

    await cubit.changeUseScheduleColors(false);
    await cubit.changeLessonColor('#3f51b5');
    await cubit.changeExamColor('not-a-colour');
    await cubit.close();

    // A stored colour is normalized to upper case, and an unusable one is
    // dropped so the built-in colour is used.
    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    expect(restored.state.useScheduleColors, isFalse);
    expect(restored.state.lessonColor, '#3F51B5');
    expect(restored.state.examColor, isEmpty);
  });

  test('hidden lessons survive cubit recreation', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    // Nothing is hidden by default.
    expect(cubit.state.skola24HiddenLessons, isEmpty);

    await cubit.changeSkola24HiddenLessons(['b-guid']);
    await cubit.close();

    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    expect(restored.state.skola24HiddenLessons, ['b-guid']);
  });

  test(
    'the tests tab starts at today by default and keeps that choice',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final cubit = SettingsCubit(preferences);

      // Past tests are imported, but the separate tests tab leaves them out
      // unless the user explicitly asks to look back.
      expect(cubit.state.gtcShowPastTests, isFalse);

      await cubit.changeGtcShowPastTests(true);
      await cubit.close();

      final restored = SettingsCubit(await SharedPreferences.getInstance());
      addTearDown(restored.close);
      expect(restored.state.gtcShowPastTests, isTrue);
    },
  );

  test('timetable filters and alarm quiet hours survive recreation', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    expect(cubit.state.skola24SavedFilters, isEmpty);
    expect(cubit.state.alarmQuietHoursEnabled, isFalse);
    expect(cubit.state.alarmSnoozeMinutes, 10);

    const preset = Skola24FilterPreset(
      id: 'filter-1',
      name: 'Math',
      subject: 'Matematik',
      teacher: 'ElBe',
    );
    await cubit.changeSkola24SavedFilters([Skola24FilterPreset.encode(preset)]);
    await cubit.changeAlarmQuietHours(
      enabled: true,
      start: 22 * 60,
      end: 7 * 60,
    );
    await cubit.changeAlarmSnoozeMinutes(15);
    await cubit.close();

    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    final decoded = Skola24FilterPreset.decodeList(
      restored.state.skola24SavedFilters,
    );
    expect(decoded.single.name, 'Math');
    expect(decoded.single.teacher, 'ElBe');
    expect(restored.state.alarmQuietHoursEnabled, isTrue);
    expect(restored.state.alarmQuietStart, 22 * 60);
    expect(restored.state.alarmQuietEnd, 7 * 60);
    expect(restored.state.alarmSnoozeMinutes, 15);
  });

  test(
    'hidden lessons are stored without duplicates or a change of order',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final cubit = SettingsCubit(preferences);

      // The list is stored sorted and deduplicated, so saving the same choice
      // twice writes the same value and does not read back as a change.
      await cubit.changeSkola24HiddenLessons(['c-guid', 'a-guid', 'c-guid']);
      expect(cubit.state.skola24HiddenLessons, ['a-guid', 'c-guid']);
      await cubit.changeSkola24HiddenLessons(['a-guid', 'c-guid']);
      expect(cubit.state.skola24HiddenLessons, ['a-guid', 'c-guid']);
      await cubit.close();

      final restored = SettingsCubit(await SharedPreferences.getInstance());
      addTearDown(restored.close);
      expect(restored.state.skola24HiddenLessons, ['a-guid', 'c-guid']);
    },
  );

  test(
    'notified lessons are remembered and round-trip through an export',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final cubit = SettingsCubit(preferences);

      // An empty choice is the default, and it means "every lesson" rather than
      // "none", so nobody's reminders change just by upgrading.
      expect(cubit.state.skola24NotifiedLessons, isEmpty);

      await cubit.changeSkola24NotifiedLessons(['c-guid', 'a-guid', 'c-guid']);
      expect(cubit.state.skola24NotifiedLessons, ['a-guid', 'c-guid']);
      await cubit.close();

      final restored = SettingsCubit(await SharedPreferences.getInstance());
      addTearDown(restored.close);
      expect(restored.state.skola24NotifiedLessons, ['a-guid', 'c-guid']);

      // The choice travels with the rest of the settings when they are
      // exported, so restoring on another device keeps the same reminders.
      final exported = restored.state.toJson();
      expect(
        FlowSettingsMapper.fromJson(exported).skola24NotifiedLessons,
        ['a-guid', 'c-guid'],
      );
    },
  );

  test('reminders have an offset to work with by default', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    // An empty list of offsets meant no reminder was ever written, so the
    // per-lesson choice had nothing to switch on or off.
    expect(cubit.state.skola24AlarmOffsets, isNotEmpty);
    expect(cubit.state.gtcAlarmOffsets, isNotEmpty);

    await cubit.close();

    // A user who deliberately cleared every offset keeps that choice: the
    // empty list they saved is read back, not replaced by the default.
    final cleared = SettingsCubit(preferences);
    await cleared.changeSkola24AlarmOffsets(const []);
    await cleared.close();
    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    expect(restored.state.skola24AlarmOffsets, isEmpty);
  });

  test('opening the tests tab takes them out of the calendar', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    // The tab is off and the tests are in the calendar, which is what a user
    // who never asked for the tab has.
    expect(cubit.state.gtcTestsTab, isFalse);
    expect(cubit.state.gtcImportToCalendar, isTrue);

    await cubit.changeGtcTestsTabOwningCalendar(true);
    expect(cubit.state.gtcTestsTab, isTrue);
    expect(
      cubit.state.gtcImportToCalendar,
      isFalse,
      reason: 'a test then has one place to be read, on the tab',
    );

    await cubit.close();

    // The choice survives a restart, so the tests stay in one place.
    final restored = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(restored.close);
    expect(restored.state.gtcTestsTab, isTrue);
    expect(restored.state.gtcImportToCalendar, isFalse);
  });

  test('the calendar import can be turned back on beside the tab', () async {
    final preferences = await SharedPreferences.getInstance();
    final cubit = SettingsCubit(preferences);

    await cubit.changeGtcTestsTabOwningCalendar(true);
    // Closing the tab does not bring the import back on its own; the user
    // asks for it, and it is remembered.
    await cubit.changeGtcImportToCalendar(true);
    expect(cubit.state.gtcImportToCalendar, isTrue);

    await cubit.changeGtcTestsTabOwningCalendar(false);
    expect(cubit.state.gtcTestsTab, isFalse);
    expect(cubit.state.gtcImportToCalendar, isTrue);
  });
}
