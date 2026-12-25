import 'package:flow/cubits/gtc.dart';
import 'package:flow/cubits/settings.dart';
import 'package:flow/cubits/skola24.dart';
import 'package:flow/helpers/notifications.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flow/theme.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:flutter_localized_locales/flutter_localized_locales.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// First-run setup: language, GTC class and appearance.
///
/// The flow is intentionally short — every choice can be changed later in
/// Settings — and every step can be skipped.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;

  /// The steps, in order.
  ///
  /// The notifications step is Android-only because Android is the only
  /// platform where the user has to grant something before a reminder can
  /// appear. A step asking about a permission that does not exist would be
  /// noise everywhere else, and the count has to follow the list or the last
  /// button and the last page stop agreeing with each other.
  late final List<Widget> _steps = [
    const _WelcomeStep(),
    const _LanguageStep(),
    const _ClassStep(),
    const _Skola24ClassStep(),
    if (needsNotificationPermission()) const _NotificationsStep(),
    const _AppearanceStep(),
  ];

  int get _stepCount => _steps.length;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= _stepCount) return;
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _finish() async {
    await context.read<SettingsCubit>().completeOnboarding();
    if (!mounted) return;
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlannerTheme.maybeOf(context) ?? PlannerColors.light();
    return PlannerTheme(
      colors: colors,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (index) => setState(() => _page = index),
                  children: _steps,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: _page == 0 ? null : () => _goTo(_page - 1),
                      child: Text(AppLocalizations.of(context).back),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _finish,
                      child: Text(AppLocalizations.of(context).onboardingSkip),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _page == _stepCount - 1
                          ? _finish
                          : () => _goTo(_page + 1),
                      child: Text(
                        _page == _stepCount - 1
                            ? AppLocalizations.of(context).onboardingFinish
                            : AppLocalizations.of(context).next,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepScaffold extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final List<Widget> children;

  const _StepScaffold({
    required this.title,
    required this.description,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = plannerColorsOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          // The step icon sits in an accent wash disc, the shape every
          // interactive mark in the app now takes.
          Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: plannerWash(colors.accent, alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: PhosphorIcon(
                icon,
                size: 40,
                color: colors.accent,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colors.text,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep();

  @override
  Widget build(BuildContext context) {
    final colors = PlannerTheme.maybeOf(context) ?? PlannerColors.light();
    return _StepScaffold(
      title: AppLocalizations.of(context).onboardingWelcomeTitle,
      description: AppLocalizations.of(context).onboardingWelcomeDescription,
      icon: PhosphorIconsLight.calendarCheck,
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Image.asset('images/logo.png', width: 120, height: 120),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          AppLocalizations.of(context).onboardingWelcomeSubtitle,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: colors.text,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _LanguageStep extends StatelessWidget {
  const _LanguageStep();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, FlowSettings>(
      buildWhen: (previous, current) => previous.locale != current.locale,
      builder: (context, state) => _StepScaffold(
        title: AppLocalizations.of(context).onboardingLanguageTitle,
        description: AppLocalizations.of(context).language,
        icon: PhosphorIconsLight.translate,
        children: [
          radioGroup<String>(
            groupValue: state.locale,
            onChanged: (value) =>
                context.read<SettingsCubit>().changeLocale(value),
            children: [
              for (final code
                  in AppLocalizations.supportedLocales
                      .map((locale) => locale.toString())
                      .toSet())
                _RadioRow<String>(
                  value: code,
                  title: _localeName(context, code),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Name of a locale in that locale, so someone reading Swedish sees
  /// "Svenska" rather than an English label.
  String _localeName(BuildContext context, String code) {
    final name = LocaleNames.of(context)?.nameOf(code) ?? code;
    // CLDR gives Swedish names in lower case while English names start with
    // a capital, so one list reads mixed. Capitalise the first letter here
    // instead of in every translation.
    return name.substring(0, 1).toUpperCase() + name.substring(1);
  }
}

class _ClassStep extends StatefulWidget {
  const _ClassStep();

  @override
  State<_ClassStep> createState() => _ClassStepState();
}

class _ClassStepState extends State<_ClassStep> {
  @override
  void initState() {
    super.initState();
    // The class picker loads classes on demand; start the fetch eagerly so
    // the list is ready when the user reaches this step.
    Future.microtask(() {
      if (!mounted) return;
      context.read<GtcCubit>().loadClasses();
    });
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return BlocBuilder<GtcCubit, GtcState>(
      builder: (context, state) => _StepScaffold(
        title: localization.onboardingClassTitle,
        description: localization.onboardingClassDescription,
        icon: PhosphorIconsLight.listChecks,
        children: [
          Text(
            localization.onboardingClassHint,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          if (state.loadingClasses)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.classListError != null)
            Text(
              state.classListError!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            )
          else if (state.classes.isEmpty)
            Text(
              localization.gtcNoClasses,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            )
          else
            radioGroup<String>(
              groupValue: state.selectedClassCode,
              onChanged: (value) => context.read<GtcCubit>().setClass(value),
              children: [
                ...state.classes.map(
                  (item) => _RadioRow<String>(
                    value: item.code,
                    title: item.displayName,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Lets the user pick the class whose Skola24 timetable is imported.
class _Skola24ClassStep extends StatefulWidget {
  const _Skola24ClassStep();

  @override
  State<_Skola24ClassStep> createState() => _Skola24ClassStepState();
}

class _Skola24ClassStepState extends State<_Skola24ClassStep> {
  @override
  void initState() {
    super.initState();
    // The class picker loads classes on demand; start the fetch eagerly so
    // the list is ready when the user reaches this step.
    Future.microtask(() {
      if (!mounted) return;
      context.read<Skola24Cubit>().loadClasses();
    });
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return BlocBuilder<Skola24Cubit, Skola24State>(
      builder: (context, state) => _StepScaffold(
        title: localization.onboardingSkola24Title,
        description: localization.onboardingSkola24Description,
        icon: PhosphorIconsLight.calendarBlank,
        children: [
          Text(
            localization.skola24PersonIdDescription,
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          if (state.loadingClasses)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.classListError != null)
            Text(
              state.classListError!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            )
          else if (state.classes.isEmpty)
            Text(
              localization.skola24NoClasses,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            )
          else
            radioGroup<String>(
              groupValue: state.classCode,
              onChanged: (value) =>
                  context.read<Skola24Cubit>().setClass(value),
              children: [
                ...state.classes.map(
                  (item) => _RadioRow<String>(
                    value: item.groupName,
                    title: item.groupName,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Asks whether reminders may be delivered, and asks the operating system in
/// the same movement.
///
/// The permission is requested the moment the user says yes rather than when
/// the first alarm falls due: by then the user has no idea why the app is
/// asking, which is the usual reason a permission gets refused. Turning it off
/// deliberately skips the request, because asking someone who has just said no
/// is how you get a second refusal.
class _NotificationsStep extends StatefulWidget {
  const _NotificationsStep();

  @override
  State<_NotificationsStep> createState() => _NotificationsStepState();
}

class _NotificationsStepState extends State<_NotificationsStep> {
  /// Null while the operating system has not been asked yet, so the step can
  /// say "not asked" rather than claiming either state.
  bool? _granted;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  /// Asks as soon as the step opens.
  ///
  /// The explanation above the switch is the context the system prompt needs in
  /// order to make sense, which is why it is asked for here rather than when the
  /// first alarm falls due — by then the user has no idea what is being asked
  /// for, and that is the usual reason a permission gets refused. Someone who
  /// has already turned reminders off is not asked again.
  Future<void> _checkPermission() async {
    if (!needsNotificationPermission()) return;
    final allowed = await areNotificationsAllowed();
    if (!mounted) return;
    setState(() => _granted = allowed);
    if (allowed) return;
    if (!context.read<SettingsCubit>().state.notificationsEnabled) return;
    final granted = await requestNotificationPermissions();
    if (!mounted) return;
    setState(() => _granted = granted);
  }

  Future<void> _setEnabled(bool enabled) async {
    final cubit = context.read<SettingsCubit>();
    cubit.changeNotificationsEnabled(enabled);
    if (!enabled) {
      setState(() => _granted = null);
      return;
    }
    final granted = await requestNotificationPermissions();
    if (!mounted) return;
    setState(() => _granted = granted);
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return BlocBuilder<SettingsCubit, FlowSettings>(
      buildWhen: (previous, current) =>
          previous.notificationsEnabled != current.notificationsEnabled,
      builder: (context, state) => _StepScaffold(
        title: localization.notificationsTitle,
        description: localization.notificationsDescription,
        icon: PhosphorIconsLight.bell,
        children: [
          SwitchListTile(
            title: Text(localization.notificationsEnable),
            value: state.notificationsEnabled,
            onChanged: _setEnabled,
          ),
          const SizedBox(height: 8),
          Text(
            _statusText(localization, enabled: state.notificationsEnabled),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  String _statusText(AppLocalizations localization, {required bool enabled}) {
    if (!enabled) return localization.notificationsPermissionDenied;
    return switch (_granted) {
      true => localization.notificationsPermissionGranted,
      false => localization.notificationsPermissionDenied,
      null => localization.notificationsNotAsked,
    };
  }
}

class _AppearanceStep extends StatelessWidget {
  const _AppearanceStep();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, FlowSettings>(
      buildWhen: (previous, current) =>
          previous.design != current.design ||
          previous.customPrimary != current.customPrimary ||
          previous.customAccent != current.customAccent ||
          previous.themeMode != current.themeMode,
      builder: (context, state) => _StepScaffold(
        title: AppLocalizations.of(context).onboardingAppearanceTitle,
        description: AppLocalizations.of(context)
            .onboardingAppearanceDescription,
        icon: PhosphorIconsLight.palette,
        children: [
          Text(
            AppLocalizations.of(context).theme,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(
                value: ThemeMode.light,
                icon: const PhosphorIcon(PhosphorIconsLight.sun),
                tooltip: AppLocalizations.of(context).light,
              ),
              ButtonSegment(
                value: ThemeMode.system,
                icon: const PhosphorIcon(PhosphorIconsLight.circleHalf),
                tooltip: AppLocalizations.of(context).systemDefault,
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: const PhosphorIcon(PhosphorIconsLight.moon),
                tooltip: AppLocalizations.of(context).dark,
              ),
            ],
            selected: {state.themeMode},
            onSelectionChanged: (selection) =>
                context.read<SettingsCubit>().changeThemeMode(selection.first),
          ),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).design,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              // The curated palettes first, then the custom design, so the
              // same list the settings show is the list this step offers.
              for (final name in getThemes())
                _DesignChip(
                  name: name,
                  selected: state.design == name,
                  onTap: () => context.read<SettingsCubit>().changeDesign(name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DesignChip extends StatelessWidget {
  final String name;
  final bool selected;
  final VoidCallback onTap;

  const _DesignChip({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(designDisplayName(context, name)),
      selected: selected,
      onSelected: (_) => onTap(),
      avatar: CircleAvatar(
        // The custom design has no entry in the scheme list, so its swatch has
        // to come from the colours actually picked rather than from a lookup.
        backgroundColor: name == kCustomDesign
            ? parseHexColor(
                SettingsCubit.maybeOf(context)?.state.customPrimary ?? '',
                kCustomDefaultPrimary,
              )
            : getFlexThemeColor(name, false).primary,
        radius: 8,
      ),
    );
  }
}

/// Radio row built from the plain [Radio] widget with a [RadioGroup]
/// ancestor, which is the current Flutter API for radio groups.
class _RadioRow<T> extends StatelessWidget {
  final T value;
  final String title;

  const _RadioRow({required this.value, required this.title});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Radio<T>(value: value),
      title: Text(title),
    );
  }
}

/// Wraps [children] in a radio group for the value type [T].
Widget radioGroup<T>({
  required T? groupValue,
  required ValueChanged<T> onChanged,
  required List<Widget> children,
}) {
  return RadioGroup<T>(
    groupValue: groupValue,
    onChanged: (value) {
      if (value != null) onChanged(value);
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
