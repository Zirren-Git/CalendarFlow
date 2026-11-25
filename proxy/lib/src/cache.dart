/// Identifies how a cache entry was obtained.
enum CacheStatus { hit, miss, stale }

/// The result of a cache lookup.
final class CacheLookup {
  final String body;
  final CacheStatus status;
  final DateTime storedAt;

  const CacheLookup({
    required this.body,
    required this.status,
    required this.storedAt,
  });
}

typedef Now = DateTime Function();

/// A small TTL cache with stale-if-error behavior and request coalescing.
final class TtlCache {
  final Duration ttl;
  final Duration staleTtl;
  final Duration staleRetryDelay;
  final int maxEntries;
  final Now _now;
  final Map<String, _CacheEntry> _entries = {};
  final Map<String, Future<CacheLookup>> _inFlight = {};

  TtlCache({
    required this.ttl,
    required this.staleTtl,
    required this.maxEntries,
    this.staleRetryDelay = const Duration(seconds: 30),
    Now? now,
  }) : _now = now ?? DateTime.now;

  Future<CacheLookup> getOrLoad(
    String key,
    Future<String> Function() loader,
  ) async {
    final now = _now();
    final current = _entries[key];
    if (current != null && now.difference(current.storedAt) < ttl) {
      _touch(key, current);
      return CacheLookup(
        body: current.body,
        status: CacheStatus.hit,
        storedAt: current.storedAt,
      );
    }

    if (current != null) {
      final nextRefreshAt = current.nextRefreshAt;
      if (nextRefreshAt != null && now.isBefore(nextRefreshAt)) {
        final stale = _staleLookup(key, current);
        if (stale != null) return stale;
      }
    }

    final existingLoad = _inFlight[key];
    if (existingLoad != null) return existingLoad;

    final load = _load(key, loader);
    _inFlight[key] = load;
    try {
      return await load;
    } finally {
      if (identical(_inFlight[key], load)) _inFlight.remove(key);
    }
  }

  Future<CacheLookup> _load(
    String key,
    Future<String> Function() loader,
  ) async {
    try {
      final body = await loader();
      final storedAt = _now();
      _entries.remove(key);
      _entries[key] = _CacheEntry(body: body, storedAt: storedAt);
      _evictIfNeeded();
      return CacheLookup(
        body: body,
        status: CacheStatus.miss,
        storedAt: storedAt,
      );
    } catch (_) {
      final stale = _entries[key];
      if (stale != null) {
        final failedAt = _now();
        if (failedAt.difference(stale.storedAt) <= staleTtl) {
          final suppressed = _CacheEntry(
            body: stale.body,
            storedAt: stale.storedAt,
            nextRefreshAt: failedAt.add(staleRetryDelay),
          );
          _entries[key] = suppressed;
          _touch(key, suppressed);
          return CacheLookup(
            body: suppressed.body,
            status: CacheStatus.stale,
            storedAt: suppressed.storedAt,
          );
        }
        _entries.remove(key);
      }
      rethrow;
    }
  }

  CacheLookup? _staleLookup(String key, _CacheEntry entry) {
    if (_now().difference(entry.storedAt) > staleTtl) {
      _entries.remove(key);
      return null;
    }
    _touch(key, entry);
    return CacheLookup(
      body: entry.body,
      status: CacheStatus.stale,
      storedAt: entry.storedAt,
    );
  }

  void _touch(String key, _CacheEntry entry) {
    _entries.remove(key);
    _entries[key] = entry;
  }

  void _evictIfNeeded() {
    while (_entries.length > maxEntries) {
      final oldestKey = _entries.keys.first;
      _entries.remove(oldestKey);
    }
  }

  void clear() {
    _entries.clear();
  }
}

final class _CacheEntry {
  final String body;
  final DateTime storedAt;
  final DateTime? nextRefreshAt;

  const _CacheEntry({
    required this.body,
    required this.storedAt,
    this.nextRefreshAt,
  });
}
