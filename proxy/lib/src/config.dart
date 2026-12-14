import 'dart:io';

/// Runtime configuration for the GTC proxy.
final class ProxyConfig {
  final String host;
  final int port;
  final List<String> allowedOrigins;
  final Duration cacheTtl;
  final Duration staleTtl;
  final Duration staleRetryDelay;
  final int maxCacheEntries;
  final int maxConcurrentRequests;
  final int rateLimitPerMinute;
  final int maxRateLimitClients;
  final Duration upstreamTimeout;
  final bool trustProxyHeaders;

  /// Exact socket addresses of reverse proxies allowed to supply client IPs.
  final List<String> trustedProxyAddresses;

  /// The Skola24 host of the school whose schedules the proxy serves.
  final String skola24Host;

  /// The Skola24 display name of the school.
  final String skola24SchoolName;

  const ProxyConfig({
    this.host = '0.0.0.0',
    this.port = 8080,
    this.allowedOrigins = const [],
    this.cacheTtl = const Duration(minutes: 5),
    this.staleTtl = const Duration(hours: 1),
    this.staleRetryDelay = const Duration(seconds: 30),
    this.maxCacheEntries = 500,
    this.maxConcurrentRequests = 20,
    this.rateLimitPerMinute = 120,
    this.maxRateLimitClients = 10000,
    this.upstreamTimeout = const Duration(seconds: 20),
    this.trustProxyHeaders = false,
    this.trustedProxyAddresses = const [],
    this.skola24Host = 'goteborgstekniskacollege.skola24.se',
    this.skola24SchoolName = 'Göteborgs Tekniska College',
  });

  factory ProxyConfig.fromEnvironment(Map<String, String> environment) {
    final cacheTtl = Duration(
      seconds: _positiveInt(
        environment,
        'CACHE_TTL_SECONDS',
        const Duration(minutes: 5).inSeconds,
      ),
    );
    final staleTtl = Duration(
      seconds: _positiveInt(
        environment,
        'CACHE_STALE_TTL_SECONDS',
        const Duration(hours: 1).inSeconds,
      ),
    );
    final staleRetryDelay = Duration(
      seconds: _positiveInt(
        environment,
        'CACHE_STALE_RETRY_DELAY_SECONDS',
        const Duration(seconds: 30).inSeconds,
      ),
    );

    if (staleTtl < cacheTtl) {
      throw const FormatException(
        'CACHE_STALE_TTL_SECONDS must be greater than or equal to '
        'CACHE_TTL_SECONDS.',
      );
    }

    final trustProxyHeaders = _boolean(
      environment,
      'TRUST_PROXY_HEADERS',
      false,
    );
    final trustedProxyAddresses = _trustedProxyAddresses(
      environment['TRUSTED_PROXY_ADDRESSES'] ?? '',
    );
    if (trustProxyHeaders && trustedProxyAddresses.isEmpty) {
      throw const FormatException(
        'TRUSTED_PROXY_ADDRESSES must list at least one proxy address when '
        'TRUST_PROXY_HEADERS is enabled.',
      );
    }

    return ProxyConfig(
      host: environment['HOST']?.trim().isNotEmpty == true
          ? environment['HOST']!.trim()
          : '0.0.0.0',
      port: _port(environment),
      allowedOrigins: parseAllowedOrigins(environment['ALLOWED_ORIGINS'] ?? ''),
      cacheTtl: cacheTtl,
      staleTtl: staleTtl,
      staleRetryDelay: staleRetryDelay,
      maxCacheEntries: _positiveInt(environment, 'MAX_CACHE_ENTRIES', 500),
      maxConcurrentRequests: _positiveInt(
        environment,
        'MAX_CONCURRENT_REQUESTS',
        20,
      ),
      rateLimitPerMinute: _positiveInt(
        environment,
        'RATE_LIMIT_PER_MINUTE',
        120,
      ),
      maxRateLimitClients: _positiveInt(
        environment,
        'MAX_RATE_LIMIT_CLIENTS',
        10000,
      ),
      upstreamTimeout: Duration(
        seconds: _positiveInt(
          environment,
          'UPSTREAM_TIMEOUT_SECONDS',
          const Duration(seconds: 20).inSeconds,
        ),
      ),
      trustProxyHeaders: trustProxyHeaders,
      trustedProxyAddresses: trustedProxyAddresses,
      skola24Host: environment['SKOLA24_HOST']?.trim().isNotEmpty == true
          ? environment['SKOLA24_HOST']!.trim()
          : 'goteborgstekniskacollege.skola24.se',
      skola24SchoolName:
          environment['SKOLA24_SCHOOL_NAME']?.trim().isNotEmpty == true
          ? environment['SKOLA24_SCHOOL_NAME']!.trim()
          : 'Göteborgs Tekniska College',
    );
  }

  static List<String> parseAllowedOrigins(String value) {
    final origins = <String>[];
    for (final part in value.split(',')) {
      final origin = part.trim();
      if (origin.isEmpty) continue;
      if (origin == '*') {
        origins.add(origin);
        continue;
      }

      final uri = Uri.tryParse(origin);
      if (uri == null ||
          !uri.hasScheme ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          (uri.path.isNotEmpty && uri.path != '/') ||
          uri.hasQuery ||
          uri.hasFragment) {
        throw FormatException(
          'ALLOWED_ORIGINS contains an invalid origin: $origin',
        );
      }
      origins.add(origin);
    }
    return List.unmodifiable(origins);
  }

  static int _port(Map<String, String> environment) {
    final port = _positiveInt(environment, 'PORT', 8080);
    if (port > 65535) {
      throw const FormatException('PORT must be between 1 and 65535.');
    }
    return port;
  }

  static int _positiveInt(
    Map<String, String> environment,
    String name,
    int fallback,
  ) {
    final raw = environment[name]?.trim();
    if (raw == null || raw.isEmpty) return fallback;

    final value = int.tryParse(raw);
    if (value == null || value <= 0) {
      throw FormatException('$name must be a positive integer.');
    }
    return value;
  }

  static List<String> _trustedProxyAddresses(String value) {
    final addresses = <String>{};
    for (final part in value.split(',')) {
      final raw = part.trim();
      if (raw.isEmpty) continue;
      final address = InternetAddress.tryParse(raw);
      if (address == null) {
        throw FormatException(
          'TRUSTED_PROXY_ADDRESSES contains an invalid IP address: $raw',
        );
      }
      addresses.add(address.address);
    }
    return List<String>.unmodifiable(addresses);
  }

  static bool _boolean(
    Map<String, String> environment,
    String name,
    bool fallback,
  ) {
    final raw = environment[name]?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) return fallback;

    switch (raw) {
      case 'true':
        return true;
      case 'false':
        return false;
      default:
        throw FormatException('$name must be either true or false.');
    }
  }
}
