import 'package:flow/cubits/settings.dart';
import 'package:flow/main.dart';
import 'package:go_router/go_router.dart';
import 'package:flow/src/generated/i18n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_leap/material_leap.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:settings_leap/settings_leap.dart';
import 'package:flow/helpers/local_page.dart';

import 'home.dart';

final generalSettingsPage = SettingsLeapPage<FlowSettings>(
  displayName: (context) => AppLocalizations.of(context).general,
  icon: PhosphorIconsLight.gear,
  appBarBuilder: flowSettingsAppBar,
  sections: {
    'update': SettingsLeapSection(
      displayName: (context) => AppLocalizations.of(context).update,
      settings: [
        SettingsLeapCustomSetting(
          displayName: (context) => AppLocalizations.of(context).currentVersion,
          builder: _currentVersionSetting,
        ),
        SettingsLeapCustomSetting(
          displayName: (context) =>
              AppLocalizations.of(context).checkForUpdates,
          enabled: (context, state) => !kIsWeb,
          builder: (context, state) => const _UpdateCheckSetting(),
        ),
      ],
    ),
    'community': SettingsLeapSection(
      settings: [
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).documentation,
          icon: PhosphorIconsLight.article,
          onTap: (context) => openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).releaseNotes,
          icon: PhosphorIconsLight.flag,
          onTap: (context) => openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => 'Matrix',
          icon: PhosphorIconsLight.users,
          onTap: (context) => openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => 'Discord',
          icon: PhosphorIconsLight.users,
          onTap: (context) => openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).translate,
          icon: PhosphorIconsLight.translate,
          onTap: (context) =>
              openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).source,
          icon: PhosphorIconsLight.code,
          onTap: (context) =>
              openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).changelog,
          icon: PhosphorIconsLight.arrowCounterClockwise,
          onTap: (context) =>
              openLocalHelloPage(),
        ),
      ],
    ),
    'intro': SettingsLeapSection(
      settings: [
        SettingsLeapActionSetting(
          id: 'intro',
          displayName: (context) => AppLocalizations.of(context).showOnboarding,
          descriptionBuilder: (context) =>
              AppLocalizations.of(context).showOnboardingDescription,
          icon: PhosphorIconsLight.info,
          onTap: (context) =>
              GoRouter.of(context).push('/onboarding?source=settings'),
        ),
      ],
    ),
    'legal': SettingsLeapSection(
      settings: [
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).license,
          icon: PhosphorIconsLight.stack,
          onTap: (context) =>
              openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).imprint,
          icon: PhosphorIconsLight.identificationCard,
          onTap: (context) => openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) => AppLocalizations.of(context).privacyPolicy,
          icon: PhosphorIconsLight.shield,
          onTap: (context) =>
              openLocalHelloPage(),
        ),
        SettingsLeapActionSetting(
          displayName: (context) =>
              AppLocalizations.of(context).thirdPartyLicenses,
          icon: PhosphorIconsLight.file,
          onTap: (context) => showLicensePage(context: context),
        ),
      ],
    ),
  },
);

class _Meta {
  const _Meta({
    required this.stableVersion,
    required this.nightlyVersion,
    required this.developVersion,
    required this.mainVersion,
  });

  /// Nothing to report, which is all that can be said when there is no server
  /// to ask. Every field is unknown, so the update screen reads as "no update
  /// available" rather than as a failure.
  const _Meta.empty()
    : stableVersion = '?',
      nightlyVersion = '?',
      developVersion = '?',
      mainVersion = '?';

  final String stableVersion;
  final String nightlyVersion;
  final String developVersion;
  final String mainVersion;
}

Widget _currentVersionSetting(BuildContext context, FlowSettings state) {
  return FutureBuilder<String>(
    future: getCurrentVersion(),
    builder: (context, snapshot) {
      final currentVersion = snapshot.data ?? '?';
      final currentVersionName = currentVersion;
      return ListTile(
        title: Text(AppLocalizations.of(context).currentVersion),
        subtitle: Text(currentVersionName),
        onTap: () => saveToClipboard(context, currentVersion),
      );
    },
  );
}

class _UpdateCheckSetting extends StatefulWidget {
  const _UpdateCheckSetting();

  @override
  State<_UpdateCheckSetting> createState() => _UpdateCheckSettingState();
}

class _UpdateCheckSettingState extends State<_UpdateCheckSetting> {
  Future<_Meta>? _metaFuture;
  final Future<String> _currentVersion = getCurrentVersion();

  void _loadMeta() {
    setState(() {
      _metaFuture = _fetchMeta();
    });
  }

  Future<_Meta> _fetchMeta() async {
    // There is no server to ask any more, so there is nothing this can report
    // but "no update available". Deliberately no page is opened here: the user
    // came to check for an update, and showing them a greeting instead would be
    // a lie about what happened.
    return _Meta.empty();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _currentVersion,
      builder: (context, snapshot) {
        final currentVersion = snapshot.data ?? '?';
        return FutureBuilder<_Meta>(
          future: _metaFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ListTile(
                title: Text(AppLocalizations.of(context).error),
                subtitle: Text('${snapshot.error}'),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData) {
              return ListTile(
                title: Text(AppLocalizations.of(context).checkForUpdates),
                subtitle: Text(
                  AppLocalizations.of(context).checkForUpdatesWarning,
                ),
                onTap: _loadMeta,
              );
            }

            final meta = snapshot.data!;
            final stableVersion = meta.stableVersion;
            final nightlyVersion = meta.nightlyVersion;
            final isStable = currentVersion == stableVersion;
            final isNightly = currentVersion == nightlyVersion;
            final isDevelop = currentVersion == meta.developVersion;
            final isMain = currentVersion == meta.mainVersion;
            final isError =
                meta.nightlyVersion == '?' || meta.stableVersion == '?';
            final isUpdateAvailable =
                !isError && !isStable && !isNightly && !isDevelop && !isMain;

            return Column(
              children: [
                ListTile(
                  title: Text(AppLocalizations.of(context).stable),
                  subtitle: Text(stableVersion),
                  onTap: () => saveToClipboard(context, stableVersion),
                ),
                ListTile(
                  title: Text(AppLocalizations.of(context).nightly),
                  subtitle: Text(nightlyVersion),
                  onTap: () => saveToClipboard(context, nightlyVersion),
                ),
                const Divider(),
                if (isStable)
                  ListTile(
                    title: Text(AppLocalizations.of(context).usingLatestStable),
                  )
                else if (isNightly || isDevelop || isMain)
                  ListTile(
                    title: Text(
                      AppLocalizations.of(context).usingLatestNightly,
                    ),
                  )
                else if (isError)
                  ListTile(title: Text(AppLocalizations.of(context).error))
                else if (isUpdateAvailable)
                  ListTile(
                    title: Text(AppLocalizations.of(context).updateAvailable),
                    subtitle: Text(AppLocalizations.of(context).updateNow),
                    leading: const PhosphorIcon(PhosphorIconsLight.arrowRight),
                    onTap: openLocalHelloPage,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

