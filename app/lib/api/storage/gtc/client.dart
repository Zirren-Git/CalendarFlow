import 'package:flow_gtc/flow_gtc.dart';
import 'package:flutter/foundation.dart';

/// Web proxy location used by the Flutter application.
///
/// The default is same-origin, matching the `/api/gtc/` route exposed by the
/// supplied nginx/Compose deployment. A production build can point at a
/// dedicated proxy with:
///
/// `flutter build web --dart-define=GTC_PROXY_URL=https://example.com/api/gtc`
const String gtcProxyUrl = String.fromEnvironment(
  'GTC_PROXY_URL',
  defaultValue: '/api/gtc',
);

/// Creates the appropriate GTC client for the current platform.
///
/// Native clients can call GTC directly. Web browsers use the Dart proxy
/// because the legacy GTC service does not send CORS headers.
GtcScheduleClient createGtcClient() {
  if (kIsWeb) {
    return ProxyGtcClient.forApiBase(
      baseUrl: resolveGtcProxyUri().toString(),
    );
  }
  return GtcClient();
}

/// Resolves the configured proxy URL against the application's base URI.
///
/// Relative values are same-origin paths. Absolute values must point at the
/// proxy's `/api/gtc` API base.
Uri resolveGtcProxyUri({String? proxyUrl, Uri? baseUri}) {
  final base = baseUri ?? Uri.base;
  final resolved = base.resolve(proxyUrl ?? gtcProxyUrl);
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
      segments.last != 'gtc') {
    throw ArgumentError.value(
      proxyUrl ?? gtcProxyUrl,
      'proxyUrl',
      'Must resolve to an absolute HTTP(S) URL ending in /api/gtc.',
    );
  }
  return resolved;
}
