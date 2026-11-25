import 'config.dart';
import 'http.dart';

/// Controls cross-origin access to proxy responses.
///
/// When no origins are configured, only an origin matching the request's own
/// scheme and authority is accepted. This keeps the default safe for a
/// same-origin deployment while still making the CORS behavior explicit.
final class CorsPolicy {
  final Set<String> _origins;
  final bool _allowAny;

  CorsPolicy(Iterable<String> allowedOrigins)
    : _origins = _normalizeOrigins(allowedOrigins),
      _allowAny = allowedOrigins.contains('*');

  factory CorsPolicy.fromEnvironment(Map<String, String> environment) {
    return CorsPolicy(
      ProxyConfig.parseAllowedOrigins(environment['ALLOWED_ORIGINS'] ?? ''),
    );
  }

  /// Returns the value for Access-Control-Allow-Origin, or null when the
  /// request origin is not allowed.
  String? allowedOrigin(ProxyRequest request) {
    final rawOrigin = request.header('origin');
    if (rawOrigin == null || rawOrigin.isEmpty || rawOrigin == 'null') {
      return null;
    }
    if (_allowAny) return '*';

    final origin = _canonicalOrigin(rawOrigin);
    if (origin == null) return null;
    if (_origins.contains(origin)) return origin;
    if (_origins.isNotEmpty) return null;

    return _isSameOrigin(origin, request) ? origin : null;
  }

  Map<String, String> headersFor(ProxyRequest request) {
    final headers = <String, String>{'Vary': 'Origin'};

    final allowed = allowedOrigin(request);
    if (allowed != null) {
      headers['Access-Control-Allow-Origin'] = allowed;
      headers['Access-Control-Expose-Headers'] =
          'Age, Cache-Control, Warning, X-Cache, X-Cache-Age, '
          'X-RateLimit-Limit, X-RateLimit-Remaining, X-RateLimit-Reset';
    }
    return headers;
  }

  static Set<String> _normalizeOrigins(Iterable<String> origins) {
    final normalized = <String>{};
    for (final origin in origins) {
      if (origin == '*') {
        normalized.add(origin);
        continue;
      }
      final canonical = _canonicalOrigin(origin);
      if (canonical == null) {
        throw FormatException('Invalid CORS origin: $origin');
      }
      normalized.add(canonical);
    }
    return normalized;
  }

  static bool _isSameOrigin(String canonicalOrigin, ProxyRequest request) {
    final rawHost = request.host;
    if (rawHost == null || rawHost.isEmpty) return false;

    final origin = Uri.tryParse(canonicalOrigin);
    final host = Uri.tryParse('http://$rawHost');
    if (origin == null || host == null) return false;
    if (origin.scheme != request.scheme) return false;
    if (origin.host.toLowerCase() != host.host.toLowerCase()) return false;

    return _effectivePort(origin) == _effectivePort(host);
  }

  static int _effectivePort(Uri uri) {
    if (uri.hasPort) return uri.port;
    return uri.scheme == 'https' ? 443 : 80;
  }

  static String? _canonicalOrigin(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }

    return Uri(
      scheme: uri.scheme.toLowerCase(),
      host: uri.host.toLowerCase(),
      port: uri.hasPort ? uri.port : null,
    ).toString();
  }
}
