import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flow_gtc/flow_gtc.dart';

import 'cache.dart';
import 'config.dart';
import 'cors.dart';
import 'http.dart';
import 'json.dart';
import 'rate_limiter.dart';
import 'upstream.dart';

/// Handles all proxy routes independently of the HTTP server implementation.
final class GtcProxyHandler {
  final GtcUpstream upstream;
  final ProxyConfig config;
  final CorsPolicy corsPolicy;
  final TtlCache cache;
  final SlidingWindowRateLimiter rateLimiter;
  final Now _now;
  late final DateTime _startedAt;

  int _activeRequests = 0;

  GtcProxyHandler({
    required this.upstream,
    required this.config,
    CorsPolicy? corsPolicy,
    TtlCache? cache,
    SlidingWindowRateLimiter? rateLimiter,
    Now? now,
  }) : corsPolicy = corsPolicy ?? CorsPolicy(config.allowedOrigins),
       cache =
           cache ??
           TtlCache(
             ttl: config.cacheTtl,
             staleTtl: config.staleTtl,
             staleRetryDelay: config.staleRetryDelay,
             maxEntries: config.maxCacheEntries,
             now: now,
           ),
       rateLimiter =
           rateLimiter ??
           SlidingWindowRateLimiter(
             requestsPerWindow: config.rateLimitPerMinute,
             maxTrackedClients: config.maxRateLimitClients,
             now: now,
           ),
       _now = now ?? DateTime.now {
    _startedAt = _now();
  }

  Future<ProxyResponse> handle(ProxyRequest request) async {
    if (request.method == 'OPTIONS') {
      if (_isKnownApiPath(request.uri.pathSegments)) {
        return ProxyResponse(
          statusCode: 204,
          body: '',
          headers: {
            ...corsPolicy.headersFor(request),
            'Access-Control-Allow-Methods': 'GET, OPTIONS',
            'Access-Control-Allow-Headers': 'Content-Type',
            'Access-Control-Max-Age': '600',
          },
        );
      }
      return _notFound(request);
    }

    if (request.method != 'GET') {
      return jsonError(
        405,
        'method_not_allowed',
        'Only GET requests are supported.',
        headers: {
          ...corsPolicy.headersFor(request),
          'Allow': 'GET, OPTIONS',
          'Cache-Control': 'no-store',
        },
      );
    }

    if (request.uri.path == '/health') {
      return _health(request);
    }

    final segments = request.uri.pathSegments;
    if (_isClassListPath(segments)) {
      return _handleClassList(request);
    }

    final classCode = _scheduleClassCode(segments);
    if (classCode != null) {
      if (!isValidGtcClassCode(classCode)) {
        return jsonError(
          400,
          'invalid_class_code',
          'Class codes must contain 1 to $maxGtcClassCodeLength Unicode '
              'letters or numbers.',
          headers: {
            ...corsPolicy.headersFor(request),
            'Cache-Control': 'no-store',
          },
        );
      }
      return _handleSchedule(request, classCode);
    }

    return _notFound(request);
  }

  Future<ProxyResponse> _handleClassList(ProxyRequest request) async {
    final decision = rateLimiter.check(_clientId(request));
    final headers = _rateLimitHeaders(decision);
    if (!decision.allowed) {
      return jsonError(
        429,
        'rate_limit_exceeded',
        'Too many requests. Retry after the rate-limit window resets.',
        headers: {
          ...corsPolicy.headersFor(request),
          ...headers,
          'Cache-Control': 'no-store',
          'Retry-After': '${_retryAfterSeconds(decision)}',
        },
      );
    }

    if (!_tryAcquireRequestSlot()) {
      return jsonError(
        503,
        'service_busy',
        'The proxy is handling too many concurrent requests.',
        headers: {
          ...corsPolicy.headersFor(request),
          ...headers,
          'Cache-Control': 'no-store',
        },
      );
    }

    try {
      final lookup = await cache.getOrLoad('classes', () async {
        final classes = await upstream.fetchClasses();
        if (classes.any((item) => !isValidGtcClassCode(item.code))) {
          throw const FormatException(
            'The GTC class list response contained an invalid class code.',
          );
        }
        return jsonEncode({
          'classes': [for (final item in classes) classToJson(item)],
        });
      });
      return _cachedResponse(request, lookup, headers);
    } catch (error) {
      return _upstreamError(
        request,
        error,
        isSchedule: false,
        headers: headers,
      );
    } finally {
      _releaseRequestSlot();
    }
  }

  Future<ProxyResponse> _handleSchedule(
    ProxyRequest request,
    String classCode,
  ) async {
    final decision = rateLimiter.check(_clientId(request));
    final headers = _rateLimitHeaders(decision);
    if (!decision.allowed) {
      return jsonError(
        429,
        'rate_limit_exceeded',
        'Too many requests. Retry after the rate-limit window resets.',
        headers: {
          ...corsPolicy.headersFor(request),
          ...headers,
          'Cache-Control': 'no-store',
          'Retry-After': '${_retryAfterSeconds(decision)}',
        },
      );
    }

    if (!_tryAcquireRequestSlot()) {
      return jsonError(
        503,
        'service_busy',
        'The proxy is handling too many concurrent requests.',
        headers: {
          ...corsPolicy.headersFor(request),
          ...headers,
          'Cache-Control': 'no-store',
        },
      );
    }

    try {
      final lookup = await cache.getOrLoad('schedule:$classCode', () async {
        final schedule = await upstream.fetchSchedule(classCode);
        if (!schedule.isValid) {
          throw const FormatException(
            'The GTC schedule response was malformed.',
          );
        }
        if (schedule.classCode != classCode) {
          throw const FormatException(
            'The GTC schedule response did not match the requested class.',
          );
        }
        return jsonEncode(scheduleToJson(schedule));
      });
      return _cachedResponse(request, lookup, headers);
    } catch (error) {
      return _upstreamError(request, error, isSchedule: true, headers: headers);
    } finally {
      _releaseRequestSlot();
    }
  }

  ProxyResponse _cachedResponse(
    ProxyRequest request,
    CacheLookup lookup,
    Map<String, String> rateHeaders,
  ) {
    final elapsed = _now().difference(lookup.storedAt);
    final ageSeconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
    final maxAge = lookup.status == CacheStatus.stale
        ? 0
        : (config.cacheTtl.inSeconds - ageSeconds)
              .clamp(0, config.cacheTtl.inSeconds)
              .toInt();
    final remainingStaleSeconds = (config.staleTtl.inSeconds - ageSeconds)
        .clamp(0, config.staleTtl.inSeconds)
        .toInt();
    final headers = <String, String>{
      ...corsPolicy.headersFor(request),
      ...rateHeaders,
      'Cache-Control': lookup.status == CacheStatus.stale
          ? 'public, max-age=0, stale-if-error=$remainingStaleSeconds'
          : 'public, max-age=$maxAge',
      'Content-Type': 'application/json; charset=utf-8',
      'X-Content-Type-Options': 'nosniff',
      'Age': '$ageSeconds',
      'X-Cache-Age': '$ageSeconds',
      'X-Cache': lookup.status.name.toUpperCase(),
    };
    if (lookup.status == CacheStatus.stale) {
      headers['Warning'] = '110 - "Response is Stale"';
    }

    return ProxyResponse(statusCode: 200, body: lookup.body, headers: headers);
  }

  ProxyResponse _upstreamError(
    ProxyRequest request,
    Object error, {
    required bool isSchedule,
    required Map<String, String> headers,
  }) {
    final responseHeaders = {
      ...corsPolicy.headersFor(request),
      ...headers,
      'Cache-Control': 'no-store',
    };

    if (error is FormatException || error is GtcParseException) {
      return jsonError(
        502,
        'invalid_upstream_response',
        'GTC returned a response that could not be parsed.',
        headers: responseHeaders,
      );
    }
    if (error is TimeoutException ||
        error is GtcTimeoutException ||
        (error is GtcException && _looksLikeTimeout(error.message))) {
      return jsonError(
        503,
        'upstream_timeout',
        'GTC did not respond before the upstream timeout.',
        headers: responseHeaders,
      );
    }
    if (error is GtcException) {
      if (isSchedule && error.statusCode == 404) {
        return jsonError(
          404,
          'class_not_found',
          'No GTC schedule was found for that class code.',
          headers: responseHeaders,
        );
      }
      return jsonError(
        502,
        'upstream_error',
        'GTC could not provide a usable response.',
        headers: responseHeaders,
      );
    }

    return jsonError(
      502,
      'upstream_error',
      'GTC could not provide a usable response.',
      headers: responseHeaders,
    );
  }

  ProxyResponse _health(ProxyRequest request) {
    final elapsed = _now().difference(_startedAt);
    return jsonResponse(
      200,
      {
        'status': 'ok',
        'service': 'flow-gtc-proxy',
        'uptimeSeconds': elapsed.isNegative ? 0 : elapsed.inSeconds,
      },
      headers: {...corsPolicy.headersFor(request), 'Cache-Control': 'no-store'},
    );
  }

  ProxyResponse _notFound(ProxyRequest request) {
    return jsonError(
      404,
      'not_found',
      'The requested endpoint does not exist.',
      headers: {...corsPolicy.headersFor(request), 'Cache-Control': 'no-store'},
    );
  }

  Map<String, String> _rateLimitHeaders(RateLimitDecision decision) {
    return {
      'X-RateLimit-Limit': '${decision.limit}',
      'X-RateLimit-Remaining': '${decision.remaining}',
      'X-RateLimit-Reset': '${decision.resetAt.millisecondsSinceEpoch ~/ 1000}',
    };
  }

  int _retryAfterSeconds(RateLimitDecision decision) {
    final seconds = decision.resetAt.difference(_now()).inSeconds;
    return seconds < 1 ? 1 : seconds;
  }

  String _clientId(ProxyRequest request) {
    if (config.trustProxyHeaders && _isTrustedProxy(request)) {
      final forwardedAddress = _forwardedClientAddress(request);
      if (forwardedAddress != null) return forwardedAddress;
    }
    return request.remoteAddress ?? 'unknown';
  }

  bool _isTrustedProxy(ProxyRequest request) {
    final remoteAddress = request.remoteAddress;
    if (remoteAddress == null) return false;
    final parsed = InternetAddress.tryParse(remoteAddress);
    if (parsed == null) return false;
    return config.trustedProxyAddresses.contains(parsed.address);
  }

  String? _forwardedClientAddress(ProxyRequest request) {
    final realIp = _parseIpAddress(request.header('x-real-ip'));
    if (realIp != null) return realIp;

    final forwardedFor = request.header('x-forwarded-for');
    if (forwardedFor == null) return null;

    for (final candidate in forwardedFor.split(',')) {
      final address = _parseIpAddress(candidate);
      if (address != null) return address;
    }
    return null;
  }

  String? _parseIpAddress(String? value) {
    if (value == null) return null;
    final address = InternetAddress.tryParse(value.trim());
    return address?.address;
  }

  bool _tryAcquireRequestSlot() {
    if (_activeRequests >= config.maxConcurrentRequests) return false;
    _activeRequests += 1;
    return true;
  }

  void _releaseRequestSlot() {
    if (_activeRequests > 0) _activeRequests -= 1;
  }

  bool _isKnownApiPath(List<String> segments) {
    return _isClassListPath(segments) || _scheduleClassCode(segments) != null;
  }

  bool _isClassListPath(List<String> segments) {
    return segments.length == 3 &&
        segments[0] == 'api' &&
        segments[1] == 'gtc' &&
        segments[2] == 'classes';
  }

  String? _scheduleClassCode(List<String> segments) {
    if (segments.length != 4 ||
        segments[0] != 'api' ||
        segments[1] != 'gtc' ||
        segments[2] != 'schedules') {
      return null;
    }
    return segments[3];
  }

  bool _looksLikeTimeout(String message) {
    final normalized = message.toLowerCase();
    return normalized.contains('timeout') ||
        normalized.contains('timed out') ||
        normalized.contains('time out');
  }
}
