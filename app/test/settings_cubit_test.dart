import 'package:flow/api/storage/remote/model.dart';
import 'package:flow/cubits/settings.dart';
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
}
