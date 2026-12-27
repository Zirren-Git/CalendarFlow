import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/update.dart';
import '../src/generated/i18n/app_localizations.dart';

/// Looks for a newer release on GitHub, at most once a day, and offers the
/// install when there is one. Wrapped around the shell so the check runs
/// only after onboarding has produced a real home screen.
class UpdateCheckGate extends StatefulWidget {
  const UpdateCheckGate({super.key, required this.child});

  final Widget child;

  @override
  State<UpdateCheckGate> createState() => _UpdateCheckGateState();
}

class _UpdateCheckGateState extends State<UpdateCheckGate> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeCheck());
  }

  Future<void> _maybeCheck() async {
    // The installer only exists for Windows; other platforms stay quiet.
    if (_checked || !Platform.isWindows) return;
    _checked = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final info = await PackageInfo.fromPlatform();
      final current = info.version;
      final lastAt = prefs.getInt('updateCheckAt') ?? 0;
      final lastVersion = prefs.getString('updateCheckVersion');
      final now = DateTime.now().millisecondsSinceEpoch;
      const day = 24 * 60 * 60 * 1000;
      if (lastVersion == current && now - lastAt < day) return;
      await prefs.setInt('updateCheckAt', now);
      await prefs.setString('updateCheckVersion', current);
      final release = await fetchLatestUpdate(current);
      if (release == null || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => _UpdateOfferDialog(release: release),
      );
    } catch (_) {
      // A broken check must never take the app down.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The offer: version, changelog, and the two ways out.
class _UpdateOfferDialog extends StatelessWidget {
  const _UpdateOfferDialog({required this.release});

  final UpdateRelease release;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(strings.newVersionAvailable(release.version)),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Text(release.changelog),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.updateLater),
        ),
        FilledButton(
          onPressed: () {
            // The dialog context dies with the dialog, so the
            // navigator is captured before the pop.
            final navigator = Navigator.of(context);
            navigator.pop();
            navigator.push(
              MaterialPageRoute<void>(
                fullscreenDialog: true,
                builder: (context) => _UpdateDownloadPage(release: release),
              ),
            );
          },
          child: Text(strings.updateInstallNow),
        ),
      ],
    );
  }
}

/// Downloads the installer with a progress bar, shows the changelog under
/// it, and hands over to the installer when the file is complete.
class _UpdateDownloadPage extends StatefulWidget {
  const _UpdateDownloadPage({required this.release});

  final UpdateRelease release;

  @override
  State<_UpdateDownloadPage> createState() => _UpdateDownloadPageState();
}

class _UpdateDownloadPageState extends State<_UpdateDownloadPage> {
  int _received = 0;
  int _total = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _download();
  }

  Future<void> _download() async {
    setState(() => _error = null);
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}${Platform.pathSeparator}'
        'flow-setup-${widget.release.version}.exe',
      );
      final client = HttpClient();
      final request = await client.getUrl(
        Uri.parse(widget.release.downloadUrl),
      );
      request.headers.set('User-Agent', 'Flow-app');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('status ${response.statusCode}');
      }
      _total = response.contentLength;
      final sink = file.openWrite();
      await for (final chunk in response) {
        _received += chunk.length;
        sink.add(chunk);
        if (mounted) setState(() {});
      }
      await sink.flush();
      await sink.close();
      client.close();
      if (!mounted) return;
      // The installer takes over from here; the running app must leave.
      await Process.start(
        file.path,
        const ['/VERYSILENT', '/NORESTART'],
      );
      exit(0);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final progress = _total > 0 ? _received / _total : null;
    return Scaffold(
      body: Center(
        child: Card(
          child: SizedBox(
            width: 520,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    strings.updateDownloading,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: progress),
                  const SizedBox(height: 8),
                  Text(
                    _error ??
                        (progress == null
                            ? ''
                            : '${(_received / 1048576).toStringAsFixed(1)}'
                                  ' / ${(_total / 1048576).toStringAsFixed(1)}'
                                  ' MB'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _download,
                      child: Text(strings.updateRetry),
                    ),
                  ],
                  const Divider(height: 32),
                  Text(
                    strings.updateWhatsNew,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Text(widget.release.changelog),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
