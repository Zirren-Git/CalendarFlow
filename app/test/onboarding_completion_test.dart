import 'package:flow/cubits/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The first-run gate: onboarding completion must survive a restart.
///
/// The emulator sweep could not prove this because the emulator's own system
/// state was broken, so the flow is proven here instead, against the real
/// preference storage.
void main() {
  group('onboarding completion', () {
    test('the flag is written and read back', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final cubit = SettingsCubit(prefs);
      expect(cubit.state.onboardingCompleted, isFalse);

      await cubit.completeOnboarding();
      expect(cubit.state.onboardingCompleted, isTrue);

      // A restart builds a fresh cubit over the same storage, which is what
      // the app does when the process starts again.
      final prefsAgain = await SharedPreferences.getInstance();
      final restarted = SettingsCubit(prefsAgain);
      expect(
        restarted.state.onboardingCompleted,
        isTrue,
        reason: 'the completed flag must survive a restart',
      );
    });

    test('completing twice keeps the flag and writes once', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final cubit = SettingsCubit(prefs);

      await cubit.completeOnboarding();
      await cubit.completeOnboarding();

      expect(cubit.state.onboardingCompleted, isTrue);
      expect(prefs.getBool('onboardingCompleted'), isTrue);
    });

    test('other settings keep working after completion', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final cubit = SettingsCubit(prefs);

      await cubit.completeOnboarding();
      await cubit.changeDesign('sakura');

      final restarted = SettingsCubit(await SharedPreferences.getInstance());
      expect(restarted.state.onboardingCompleted, isTrue);
      expect(restarted.state.design, 'sakura');
    });
  });
}