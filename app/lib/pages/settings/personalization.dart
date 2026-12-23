import 'dart:io';

import 'package:flow/helpers/color_picker.dart';
import 'package:flow/helpers/date.dart';
import 'package:flow/helpers/notifications.dart';
import 'package:flow/cubits/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localized_locales/flutter_localized_locales.dart';
import 'package:intl/intl.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:flow/helpers/theme_mode.dart';
import 'package:flow/theme.dart';
import 'package:flow/ui/planner/theme/planner_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:window_manager/window_manager.dart';

import 'package:settings_leap/settings_leap.dart';

import 'home.dart';

String _getLocaleName(BuildContext context, String locale) {
  if (locale.isEmpty) return AppLocalizations.of(context).systemLocale;
  final name =
      LocaleNames.of(context)?.nameOf(locale.replaceAll('-', '_')) ?? locale;
  // CLDR gives Swedish names in lower case while English names start with a
  // capital, so one list reads mixed. Capitalise the first letter here.
  return name.substring(0, 1).toUpperCase() + name.substring(1);
}

String _getDensityName(BuildContext context, ThemeDensity density) =>
    switch (density) {
      ThemeDensity.system => AppLocalizations.of(context).systemTheme,
      ThemeDensity.maximize => LeapLocalizations.of(context).maximize,
      ThemeDensity.desktop => AppLocalizations.of(context).desktop,
      ThemeDensity.compact => AppLocalizations.of(context).compact,
      ThemeDensity.standard => AppLocalizations.of(context).standard,
      ThemeDensity.comfortable => AppLocalizations.of(context).comfortable,
    };

// Personalization is the general page: it is the one the settings open on, so
// it carries the general name and comes first in the tree.
final personalizationSettingsPage = SettingsLeapPage<FlowSettings>(
  displayName: (context) => AppLocalizations.of(context).general,
  icon: PhosphorIconsLight.monitor,
  appBarBuilder: flowSettingsAppBar,
  sections: {
    'notifications': SettingsLeapSection(
      displayName: (context) => AppLocalizations.of(context).notificationsTitle,
      settings: [
        SettingsLeapCustomSetting<FlowSettings>(
          id: 'notificationsEnabled',
          displayName: (context) =>
              AppLocalizations.of(context).notificationsEnable,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).notificationsDescription,
          icon: PhosphorIconsLight.bell,
          enabled: (context, state) => needsNotificationPermission(),
          builder: (context, state) =>
              _NotificationsSetting(enabled: state.notificationsEnabled),
        ),
      ],
    ),
    'appearance': SettingsLeapSection(
      settings: [
        SettingsLeapEnumSetting<FlowSettings, String>(
          id: 'design',
          displayName: (context) => AppLocalizations.of(context).design,
          icon: PhosphorIconsLight.palette,
          values: ['', ...getThemes()],
          read: (state) => state.design,
          write: (context, value) =>
              context.read<SettingsCubit>().changeDesign(value),
          // The design names are the scheme names, which are proper nouns in English.
          // Localising them here keeps the row reading like the onboarding chips that
          // introduce them, rather than mixing "Anpassad" and "Classic" in one screen.
          valueLabel: (context, value) => value.isEmpty
              ? AppLocalizations.of(context).systemDefault
              : designDisplayName(context, value),
          valueLeadingBuilder: (context, value) => _ThemeBox(
            theme: getThemeData(
              value,
              false,
              null,
              null,
              false,
              // The custom design is only previewed correctly with the colours
              // actually picked, so the box reads them rather than trusting the
              // name to describe a palette.
              customColorsFromSettings(
                SettingsCubit.maybeOf(context)?.state.customPrimary ??
                    kCustomDefaultPrimaryHex,
                SettingsCubit.maybeOf(context)?.state.customAccent ??
                    kCustomDefaultAccentHex,
              ),
              SettingsCubit.maybeOf(context)?.state.customGradient ?? false,
            ),
          ),
        ),
        SettingsLeapCustomSetting<FlowSettings>(
          id: 'customPrimary',
          displayName: (context) =>
              AppLocalizations.of(context).customMainColor,
          icon: PhosphorIconsLight.palette,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).customMainColorHint,
          builder: (context, state) => _ColorSettingTile(
            label: AppLocalizations.of(context).customMainColor,
            hex: state.customPrimary,
            onPicked: (hex) =>
                context.read<SettingsCubit>().changeCustomPrimary(hex),
          ),
        ),
        SettingsLeapCustomSetting<FlowSettings>(
          id: 'customAccent',
          displayName: (context) =>
              AppLocalizations.of(context).customAccentColor,
          icon: PhosphorIconsLight.drop,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).customAccentColorHint,
          builder: (context, state) => _ColorSettingTile(
            label: AppLocalizations.of(context).customAccentColor,
            hex: state.customAccent,
            onPicked: (hex) =>
                context.read<SettingsCubit>().changeCustomAccent(hex),
          ),
        ),
        SettingsLeapCustomSetting<FlowSettings>(
          id: 'customGradient',
          displayName: (context) => AppLocalizations.of(context).customGradient,
          icon: PhosphorIconsLight.gradient,
          enabled: (context, state) => isCustomDesign(context),
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).customGradientHint,
          builder: (context, state) => SwitchListTile(
            title: Text(
              AppLocalizations.of(context).customColorsOnlyForCustomDesign,
            ),
            value: state.customGradient,
            onChanged: (value) =>
                context.read<SettingsCubit>().changeCustomGradient(value),
          ),
        ),
        SettingsLeapCustomSetting<FlowSettings>(
          id: 'eraseOnUpdate',
          displayName: (context) =>
              AppLocalizations.of(context).eraseOnUpdateTitle,
          icon: PhosphorIconsLight.trash,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).eraseOnUpdateDescription,
          builder: (context, state) => const _EraseOnUpdateTile(),
        ),
        SettingsLeapEnumSetting<FlowSettings, ThemeMode>(
          id: 'themeMode',
          displayName: (context) => AppLocalizations.of(context).theme,
          icon: PhosphorIconsLight.eye,
          values: ThemeMode.values,
          read: (state) => state.themeMode,
          write: (context, value) =>
              context.read<SettingsCubit>().changeThemeMode(value),
          valueLabel: (context, value) => value.getDisplayString(context),
          valueLeadingBuilder: (context, value) => PhosphorIcon(value.icon),
        ),
        SettingsLeapEnumSetting<FlowSettings, String>(
          id: 'locale',
          displayName: (context) => AppLocalizations.of(context).language,
          icon: PhosphorIconsLight.translate,
          values: [
            '',
            ...AppLocalizations.supportedLocales.map((e) => e.toString()),
          ],
          read: (state) => state.locale,
          write: (context, value) =>
              context.read<SettingsCubit>().changeLocale(value),
          valueLabel: (context, value) => _getLocaleName(context, value),
        ),
        SettingsLeapEnumSetting<FlowSettings, ThemeDensity>(
          id: 'density',
          displayName: (context) => AppLocalizations.of(context).density,
          icon: PhosphorIconsLight.gridNine,
          values: ThemeDensity.values,
          read: (state) => state.density,
          write: (context, value) =>
              context.read<SettingsCubit>().changeDensity(value),
          valueLabel: (context, value) => _getDensityName(context, value),
        ),
        SettingsLeapEnumSetting<FlowSettings, int>(
          id: 'startOfWeek',
          displayName: (context) => AppLocalizations.of(context).startOfWeek,
          icon: PhosphorIconsLight.calendar,
          values: List.generate(7, (index) => index),
          read: (state) => state.startOfWeek,
          write: (context, value) =>
              context.read<SettingsCubit>().changeStartOfWeek(value),
          valueLabel: (context, value) =>
              DateFormat.EEEE(Localizations.localeOf(context).languageCode)
                  .formatCapitalized(
                    DateTime.now().startOfWeek.add(Duration(days: value)),
                  ),
        ),
        SettingsLeapBoolSetting(
          id: 'nativeTitleBar',
          displayName: (context) => AppLocalizations.of(context).nativeTitleBar,
          icon: PhosphorIconsLight.textT,
          enabled: (context, state) =>
              !kIsWeb &&
              (Platform.isWindows || Platform.isLinux || Platform.isMacOS),
          read: (state) => state.nativeTitleBar,
          write: (context, value) {
            context.read<SettingsCubit>().changeNativeTitleBar(value);
            windowManager.setTitleBarStyle(
              value ? TitleBarStyle.normal : TitleBarStyle.hidden,
            );
          },
        ),
        SettingsLeapBoolSetting(
          id: 'highContrast',
          displayName: (context) => AppLocalizations.of(context).highContrast,
          icon: PhosphorIconsLight.circleHalf,
          read: (state) => state.highContrast,
          write: (context, value) =>
              context.read<SettingsCubit>().changeHighContrast(value),
        ),
      ],
    ),
  },
);

/// Whether the design the user picked is the one built from their own colours.
///
/// A setting whose `enabled` is false is not shown at all, so returning false
/// here is what keeps the colour rows out of the way until they mean something.
bool isCustomDesign(BuildContext context) =>
    SettingsCubit.maybeOf(context)?.state.design == kCustomDesign;

/// A settings row that opens the picker for one of the custom design's colours.
/// The notifications switch, which asks for the permission again as soon as it
/// is turned back on.
///
/// The request lives here as well as in the onboarding because the two are the
/// same decision at different times: someone who turned notifications off and
/// later wants them back should not have to find their way through the system
/// settings to get there.
class _NotificationsSetting extends StatelessWidget {
  final bool enabled;

  const _NotificationsSetting({required this.enabled});

  Future<void> _setEnabled(BuildContext context, bool enabled) async {
    await context.read<SettingsCubit>().changeNotificationsEnabled(enabled);
    if (!enabled || !context.mounted) return;
    await requestNotificationPermissions();
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: enabled,
      onChanged: (value) => _setEnabled(context, value),
    );
  }
}

class _ColorSettingTile extends StatelessWidget {
  final String label;
  final String hex;
  final ValueChanged<String> onPicked;

  const _ColorSettingTile({
    required this.label,
    required this.hex,
    required this.onPicked,
  });

  @override
  Widget build(BuildContext context) {
    final color = parseHexColor(hex, kCustomDefaultPrimary);
    return ListTile(
      leading: CircleAvatar(backgroundColor: color),
      title: Text(hex),
      subtitle: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: plannerColorsOf(context).textMuted,
        ),
      ),
      trailing: const PhosphorIcon(PhosphorIconsLight.pen),
      onTap: () async {
        final picked = await showColorPicker(context, initial: color);
        if (picked != null) onPicked(colorToHex(picked));
      },
    );
  }
}

class _ThemeBox extends StatelessWidget {
  final ThemeData theme;
  static const double size = 12;
  const _ThemeBox({required this.theme});

  @override
  Widget build(BuildContext context) {
    // 2x2 grid of colors
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(size),
                ),
              ),
            ),
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: theme.colorScheme.secondary,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(size),
                ),
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(size),
                ),
              ),
            ),
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: theme.colorScheme.tertiary,
                borderRadius: const BorderRadius.only(
                  bottomRight: Radius.circular(size),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The opt-in wipe row: reads and writes its own preference, because the flag
/// lives outside [FlowSettings] on purpose: the wipe must be readable at
/// startup, before the settings cubit exists.
class _EraseOnUpdateTile extends StatefulWidget {
  const _EraseOnUpdateTile();

  @override
  State<_EraseOnUpdateTile> createState() => _EraseOnUpdateTileState();
}

class _EraseOnUpdateTileState extends State<_EraseOnUpdateTile> {
  bool? _enabled;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _enabled = prefs.getBool('eraseOnUpdate') ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    return SwitchListTile(
      title: Text(localization.eraseOnUpdateTitle),
      subtitle: Text(localization.eraseOnUpdateDescription),
      value: _enabled ?? false,
      onChanged: (value) async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('eraseOnUpdate', value);
        if (mounted) setState(() => _enabled = value);
      },
    );
  }
}
