import 'dart:convert';

import 'package:http/http.dart' as http;

/// One GitHub release that is newer than the running build.
class UpdateRelease {
  const UpdateRelease({
    required this.version,
    required this.changelog,
    required this.downloadUrl,
  });

  /// The release tag without the leading `v`, e.g. `5.8.0`.
  final String version;

  /// The release body, shown as the changelog under the progress bar.
  final String changelog;

  /// Direct download URL of the Windows installer asset.
  final String downloadUrl;
}

/// Compares two dotted version numbers numerically, segment by segment.
///
/// Returns a positive number when [a] is newer, a negative number when [a]
/// is older and zero when they are equal. Missing or unparsable segments
/// count as zero, so `5.8` and `5.8.0` compare equal.
int compareVersions(String a, String b) {
  final left = _segments(a);
  final right = _segments(b);
  final length = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l - r;
  }
  return 0;
}

List<int> _segments(String version) {
  return version
      .split('.')
      .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();
}

/// Matches the Windows installer asset of a release.
final RegExp _installerAsset =
    RegExp(r'flow-windows-setup-[0-9][0-9.]*\.exe$');

/// Builds an [UpdateRelease] from a decoded GitHub `releases/latest`
/// response, or `null` when the release is not newer than [currentVersion]
/// or ships no Windows installer.
UpdateRelease? parseUpdateResponse(
  Map<String, dynamic> json,
  String currentVersion,
) {
  final tag = json['tag_name'];
  if (tag is! String || tag.isEmpty) return null;
  final version = tag.startsWith('v') ? tag.substring(1) : tag;
  if (compareVersions(version, currentVersion) <= 0) return null;

  final assets = json['assets'];
  if (assets is! List) return null;
  String? url;
  for (final asset in assets) {
    if (asset is! Map) continue;
    final name = asset['name'];
    final download = asset['browser_download_url'];
    if (name is String &&
        download is String &&
        _installerAsset.hasMatch(name)) {
      url = download;
      break;
    }
  }
  if (url == null) return null;

  final body = json['body'];
  return UpdateRelease(
    version: version,
    changelog: body is String ? body : '',
    downloadUrl: url,
  );
}

/// Fetches the newest published release and compares it with the running
/// build. Any network or parsing problem yields `null`: a failed check must
/// never interrupt the app.
Future<UpdateRelease?> fetchLatestUpdate(String currentVersion) async {
  try {
    final response = await http.get(
      Uri.parse(
        'https://api.github.com/repos/Zirren-Git/CalendarFlow/releases/latest',
      ),
      headers: const {
        'User-Agent': 'Flow-app',
        'Accept': 'application/vnd.github+json',
      },
    );
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    return parseUpdateResponse(decoded, currentVersion);
  } catch (_) {
    return null;
  }
}
