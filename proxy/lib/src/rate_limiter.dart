import 'cache.dart';

/// The result of a per-client rate-limit check.
final class RateLimitDecision {
  final bool allowed;
  final int limit;
  final int remaining;
  final DateTime resetAt;

  const RateLimitDecision({
    required this.allowed,
    required this.limit,
    required this.remaining,
    required this.resetAt,
  });
}

/// A bounded-memory sliding-window rate limiter keyed by client IP address.
final class SlidingWindowRateLimiter {
  final int requestsPerWindow;
  final int maxTrackedClients;
  final Duration window;
  final Now _now;
  final Map<String, List<DateTime>> _requests = {};

  SlidingWindowRateLimiter({
    required this.requestsPerWindow,
    this.maxTrackedClients = 10000,
    this.window = const Duration(minutes: 1),
    Now? now,
  }) : assert(requestsPerWindow > 0),
       assert(maxTrackedClients > 0),
       _now = now ?? DateTime.now;

  int get trackedClientCount => _requests.length;

  RateLimitDecision check(String clientId) {
    final now = _now();
    final cutoff = now.subtract(window);
    if (!_requests.containsKey(clientId)) {
      _removeExpiredClients(cutoff);
      if (_requests.length >= maxTrackedClients) {
        return RateLimitDecision(
          allowed: false,
          limit: requestsPerWindow,
          remaining: 0,
          resetAt: _nextCapacityReset(now),
        );
      }
    }
    final timestamps = _requests.putIfAbsent(clientId, () => <DateTime>[]);
    timestamps.removeWhere((timestamp) => !timestamp.isAfter(cutoff));

    if (timestamps.length >= requestsPerWindow) {
      final resetAt = timestamps.first.add(window);
      _removeExpiredClients(cutoff);
      return RateLimitDecision(
        allowed: false,
        limit: requestsPerWindow,
        remaining: 0,
        resetAt: resetAt,
      );
    }

    timestamps.add(now);
    final resetAt = timestamps.first.add(window);
    _removeExpiredClients(cutoff);
    return RateLimitDecision(
      allowed: true,
      limit: requestsPerWindow,
      remaining: requestsPerWindow - timestamps.length,
      resetAt: resetAt,
    );
  }

  DateTime _nextCapacityReset(DateTime fallback) {
    DateTime? earliest;
    for (final timestamps in _requests.values) {
      if (timestamps.isEmpty) continue;
      final candidate = timestamps.first.add(window);
      if (earliest == null || candidate.isBefore(earliest)) {
        earliest = candidate;
      }
    }
    return earliest ?? fallback.add(window);
  }

  void _removeExpiredClients(DateTime cutoff) {
    _requests.removeWhere(
      (_, timestamps) =>
          timestamps.isEmpty ||
          timestamps.every((time) => !time.isAfter(cutoff)),
    );
  }
}
