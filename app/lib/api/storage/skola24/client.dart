/// Creation of the Skola24 client used by the application.
library;

import 'package:flow_skola24/flow_skola24.dart';
import 'package:flutter/foundation.dart';

/// Web proxy location used by the Flutter application.
///
/// The default is same-origin, matching the `/api/skola24/` route exposed by
/// the supplied nginx/Compose deployment. A production build can point at a
/// dedicated proxy with:
///
/// `flutter build web --dart-define=SKOLA24_PROXY_URL=https://example.com/api/skola24`
const String skola24ProxyUrl = String.fromEnvironment(
  'SKOLA24_PROXY_URL',
  defaultValue: '/api/skola24',
);

/// Creates the appropriate Skola24 client for the current platform.
///
/// Native clients can call Skola24 directly. Web browsers use the Dart proxy
/// because the Skola24 API does not send CORS headers.
Skola24ScheduleClient createSkola24Client() {
  if (kIsWeb) {
    return ProxySkola24Client.forApiBase(
      baseUrl: resolveSkola24ProxyUri().toString(),
    );
  }
  return Skola24Client();
}

/// Resolves the configured proxy URL against the application's base URI.
///
/// Relative values are same-origin paths. Absolute values must point at the
/// proxy's `/api/skola24` API base.
Uri resolveSkola24ProxyUri({String? proxyUrl, Uri? baseUri}) {
  final base = baseUri ?? Uri.base;
  final resolved = base.resolve(proxyUrl ?? skola24ProxyUrl);
  final segments = resolved.pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  if (!resolved.isAbsolute ||
      (resolved.scheme != 'http' && resolved.scheme != 'https') ||
      resolved.host.isEmpty ||
      resolved.userInfo.isNotEmpty ||
      resolved.hasQuery ||
      resolved.hasFragment ||
      segments.length < 2 ||
      segments[segments.length - 2] != 'api' ||
      segments.last != 'skola24') {
    throw ArgumentError.value(
      proxyUrl ?? skola24ProxyUrl,
      'proxyUrl',
      'Must resolve to an absolute HTTP(S) URL ending in /api/skola24.',
    );
  }
  return resolved;
}
