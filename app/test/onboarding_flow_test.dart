import 'package:flow/cubits/settings.dart';
import 'package:flow/pages/onboarding/onboarding_page.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the first-run guide and steps forward through it.
///
/// The guide is the first thing a new user sees and is several hundred lines of
/// steps, but the only tests that touched it checked which screen a first run
/// lands on, never that the steps themselves render. A crash in any step would
/// stop a new user at the door with nothing to catch it.
///
/// Only the first step is walked. The two class steps fetch from the school
/// sites, which a unit test must not do, so the claim here is that the guide
/// renders and advances rather than that it completes.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('the guide renders and the first step advances', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsCubit(await SharedPreferences.getInstance());
    addTearDown(settings.close);
    expect(settings.state.onboardingCompleted, isFalse);

    final router = GoRouter(
      initialLocation: '/onboarding',
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (_, _) => const OnboardingPage(),
        ),
        GoRoute(path: '/', builder: (_, _) => const _Home()),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider.value(
        value: settings,
        child: MaterialApp.router(
          routerConfig: router,
          // The real app supplies these. Without them AppLocalizations.of
          // finds nothing and the very first step throws on a null.
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final localizations = AppLocalizations.of(
      tester.element(find.byType(OnboardingPage)),
    );

    // The welcome title, the next button and the skip are all on step one.
    expect(find.text(localizations.onboardingWelcomeTitle), findsOneWidget);
    expect(find.text(localizations.next), findsOneWidget);
    expect(find.text(localizations.onboardingSkip), findsOneWidget);

    // Advancing is the part no test did, and it must not throw.
    await tester.tap(find.text(localizations.next), warnIfMissed: false);
    await tester.pumpAndSettle();

    // The welcome step is no longer on screen, which is the only quiet proof
    // the page moved forward.
    expect(find.text(localizations.onboardingWelcomeTitle), findsNothing);
    // And the guide has not silently finished: onboarding is still open.
    expect(settings.state.onboardingCompleted, isFalse);
  });
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => const SizedBox();
}
