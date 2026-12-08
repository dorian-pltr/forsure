import 'dart:async';
import 'dart:convert';

import 'api_config.dart';
import 'database_helper.dart';
import 'log_service.dart';

/// Standard cache tags for cross-screen invalidation.
class CacheTags {
  static const accounts = 'accounts';
  static const transactions = 'transactions';
  static const budgets = 'budgets';
  static const investments = 'investments';
  static const cashFlow = 'cash_flow';
  static const activity = 'activity';
  static const references = 'references';
}

/// Standard TTLs by domain.
class CacheTtls {
  static const balanceSheet = Duration(minutes: 5);
  static const accounts = Duration(minutes: 5);
  static const transactions = Duration(minutes: 5);
  static const accountDetail = Duration(minutes: 5);
  static const investmentsPositions = Duration(minutes: 15);
  static const investmentsReport = Duration(minutes: 15);
  static const budgets = Duration(minutes: 30);
  static const cashFlow = Duration(minutes: 30);
  static const activity = Duration(minutes: 5);
  static const references = Duration(hours: 6);

  static const defaultMaxAge = Duration(days: 30);
  static const _previousDefaultMaxAge = Duration(days: 7);
}

enum CacheFreshness { fresh, stale, expired }

class CacheSnapshot {
  const CacheSnapshot({
    required this.key,
    required this.payload,
    required this.fetchedAt,
    required this.ttl,
    required this.maxAge,
    required this.tags,
  });

  final String key;
  final Object? payload;
  final DateTime fetchedAt;
  final Duration ttl;
  final Duration maxAge;
  final List<String> tags;

  CacheFreshness freshnessAt(DateTime now, {Duration? currentTtl}) {
    if (fetchedAt.millisecondsSinceEpoch <= 0) return CacheFreshness.stale;
    final age = now.difference(fetchedAt);
    if (age > maxAge) return CacheFreshness.expired;
    if (age <= (currentTtl ?? ttl)) return CacheFreshness.fresh;
    return CacheFreshness.stale;
  }

  bool isFreshAt(DateTime now, {Duration? currentTtl}) =>
      freshnessAt(now, currentTtl: currentTtl) == CacheFreshness.fresh;
}

/// Abstract persistence backend so unit tests can run without sqflite FFI.
abstract class CachePersistence {
  Future<void> put(Map<String, dynamic> row);
  Future<Map<String, dynamic>?> get(String cacheKey);
  Future<List<Map<String, dynamic>>> getByScope(String scope);
  Future<void> markStale(Iterable<String> cacheKeys);
  Future<void> clear({String? scope});
}

class _SqliteCachePersistence implements CachePersistence {
  _SqliteCachePersistence(this._db);
  final DatabaseHelper _db;

  @override
  Future<void> put(Map<String, dynamic> row) => _db.putApiCache(row);

  @override
  Future<Map<String, dynamic>?> get(String cacheKey) =>
      _db.getApiCache(cacheKey);

  @override
  Future<List<Map<String, dynamic>>> getByScope(String scope) =>
      _db.getApiCacheByScope(scope);

  @override
  Future<void> markStale(Iterable<String> cacheKeys) =>
      _db.markApiCacheStale(cacheKeys);

  @override
  Future<void> clear({String? scope}) => _db.clearApiCache(scope: scope);
}

/// In-memory persistence backend for tests.
class MemoryCachePersistence implements CachePersistence {
  final Map<String, Map<String, dynamic>> _rows = {};

  @override
  Future<void> put(Map<String, dynamic> row) async {
    _rows[row['cache_key'] as String] = Map<String, dynamic>.from(row);
  }

  @override
  Future<Map<String, dynamic>?> get(String cacheKey) async {
    final row = _rows[cacheKey];
    return row != null ? Map<String, dynamic>.from(row) : null;
  }

  @override
  Future<List<Map<String, dynamic>>> getByScope(String scope) async {
    return _rows.values
        .where((r) => r['scope'] == scope)
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<void> markStale(Iterable<String> cacheKeys) async {
    for (final key in cacheKeys) {
      final row = _rows[key];
      if (row != null) row['fetched_at'] = 0;
    }
  }

  @override
  Future<void> clear({String? scope}) async {
    if (scope == null) {
      _rows.clear();
    } else {
      _rows.removeWhere((_, r) => r['scope'] == scope);
    }
  }
}

/// Unified L1 (RAM) + L2 (SQLite) cache with SWR, TTL, in-flight deduplication,
/// tag-based soft invalidation, and (baseUrl, userId) scoping.
class CacheRepository {
  CacheRepository({
    CachePersistence? persistence,
    DateTime Function()? clock,
  })  : _persistence =
            persistence ?? _SqliteCachePersistence(DatabaseHelper.instance),
        _clock = clock ?? DateTime.now;

  static final CacheRepository instance = CacheRepository();

  final CachePersistence _persistence;
  final DateTime Function() _clock;
  final LogService _log = LogService.instance;

  final Map<String, CacheSnapshot> _memory = {};
  final Map<String, Future<Object?>> _inFlight = {};
  String _activeScope = 'default';
  int _generation = 0;
  Future<void> _pendingMutation = Future.value();
  Future<void>? _clearing;

  /// Listeners notified whenever a tag invalidation occurs so active tabs can
  /// react or mark themselves stale.
  final List<void Function(Set<String> tags)> _invalidationListeners = [];

  String get activeScope => _activeScope;
  int get generation => _generation;

  void setScope({required String baseUrl, String? userId}) {
    final normalizedUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final nextScope = '$normalizedUrl|${userId ?? 'anon'}';
    if (nextScope == _activeScope) return;
    _activeScope = nextScope;
    _generation++;
    _memory.clear();
    _inFlight.clear();
  }

  void ensureDefaultScope({String? userId}) {
    setScope(baseUrl: ApiConfig.baseUrl, userId: userId);
  }

  void addInvalidationListener(void Function(Set<String> tags) listener) {
    _invalidationListeners.add(listener);
  }

  void removeInvalidationListener(void Function(Set<String> tags) listener) {
    _invalidationListeners.remove(listener);
  }

  String _scopedKey(String key) => '$_activeScope::$key';

  Future<void> _mutate(Future<void> Function() operation) {
    final mutation = _pendingMutation.then((_) => operation());
    _pendingMutation = mutation.then<void>((_) {}, onError: (Object _) {});
    return mutation;
  }

  /// Reads L1 then L2 without hitting the network. Returns null if absent or
  /// past [maxAge] (unless [allowExpired] is true, e.g. when offline).
  Future<CacheSnapshot?> read(
    String key, {
    bool allowExpired = false,
  }) async {
    final fullKey = _scopedKey(key);
    final generation = _generation;
    final now = _clock();

    final mem = _memory[fullKey];
    if (mem != null) {
      if (allowExpired || mem.freshnessAt(now) != CacheFreshness.expired) {
        return mem;
      }
      return null;
    }

    try {
      final clearing = _clearing;
      if (clearing != null) await clearing;
      final row = await _persistence.get(fullKey);
      if (row == null || generation != _generation) return null;
      final decoded = jsonDecode(row['payload'] as String);
      final tags = (jsonDecode(row['tags'] as String) as List<dynamic>)
          .map((e) => e.toString())
          .toList();
      final savedMaxAge = Duration(milliseconds: row['max_age_ms'] as int);
      // Earlier builds persisted the seven-day default in each SQLite row.
      final maxAge = savedMaxAge == CacheTtls._previousDefaultMaxAge
          ? CacheTtls.defaultMaxAge
          : savedMaxAge;
      final snapshot = CacheSnapshot(
        key: key,
        payload: decoded,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(row['fetched_at'] as int),
        ttl: Duration(milliseconds: row['ttl_ms'] as int),
        maxAge: maxAge,
        tags: tags,
      );
      _memory[fullKey] = snapshot;
      if (allowExpired || snapshot.freshnessAt(now) != CacheFreshness.expired) {
        return snapshot;
      }
      return null;
    } catch (e) {
      _log.warning('CacheRepository', 'Failed reading cache: ${e.runtimeType}');
      return null;
    }
  }

  /// Writes JSON-encodable [payload] to L1 and L2.
  Future<CacheSnapshot> write(
    String key,
    Object? payload, {
    required Duration ttl,
    Duration maxAge = CacheTtls.defaultMaxAge,
    List<String> tags = const [],
  }) async {
    final scope = _activeScope;
    final fullKey = _scopedKey(key);
    final generation = _generation;
    final now = _clock();
    final snapshot = CacheSnapshot(
      key: key,
      payload: payload,
      fetchedAt: now,
      ttl: ttl,
      maxAge: maxAge,
      tags: List<String>.unmodifiable(tags),
    );
    _memory[fullKey] = snapshot;

    try {
      await _mutate(() async {
        if (generation != _generation) return;
        await _persistence.put({
          'cache_key': fullKey,
          'scope': scope,
          'tags': jsonEncode(tags),
          'payload': jsonEncode(payload),
          'fetched_at': now.millisecondsSinceEpoch,
          'ttl_ms': ttl.inMilliseconds,
          'max_age_ms': maxAge.inMilliseconds,
        });
      });
    } catch (e) {
      _log.warning('CacheRepository', 'Failed persisting cache: ${e.runtimeType}');
    }
    return snapshot;
  }

  /// Deduplicated fetch + persist helper.
  ///
  /// If [forceRefresh] is false and a fresh snapshot exists, returns it without
  /// invoking [fetcher]. Otherwise invokes [fetcher] (deduplicating concurrent
  /// callers on the same key) and persists the result.
  Future<T> fetchAndCache<T>(
    String key, {
    required Future<Object?> Function() fetcher,
    required T Function(Object? json) decode,
    required Duration ttl,
    Duration maxAge = CacheTtls.defaultMaxAge,
    List<String> tags = const [],
    bool forceRefresh = false,
  }) async {
    final fullKey = _scopedKey(key);
    final generation = _generation;
    void checkScope() {
      if (_generation != generation) throw StateError('Cache session changed');
    }

    if (!forceRefresh) {
      final cached = await read(key);
      checkScope();
      if (cached != null && cached.isFreshAt(_clock(), currentTtl: ttl)) {
        return decode(cached.payload);
      }
    }

    final existing = _inFlight[fullKey];
    if (existing != null) {
      final payload = await existing;
      checkScope();
      return decode(payload);
    }

    final future = () async {
      final payload = await fetcher();
      checkScope();
      await write(
        key,
        payload,
        ttl: ttl,
        maxAge: maxAge,
        tags: tags,
      );
      return payload;
    }();

    _inFlight[fullKey] = future;
    try {
      final payload = await future;
      checkScope();
      return decode(payload);
    } finally {
      if (identical(_inFlight[fullKey], future)) {
        _inFlight.remove(fullKey);
      }
    }
  }

  /// Soft-invalidates all entries matching any tag in [tags]: keeps their
  /// cached payload displayable while forcing the next read/tab-visit to
  /// revalidate in the background.
  Future<void> invalidateTags(Iterable<String> tags) async {
    final tagSet = tags.toSet();
    if (tagSet.isEmpty) return;
    final generation = _generation;

    final staleEpoch = DateTime.fromMillisecondsSinceEpoch(0);
    for (final entry in _memory.entries.toList()) {
      if (!entry.key.startsWith('$_activeScope::')) continue;
      if (entry.value.tags.any(tagSet.contains)) {
        _memory[entry.key] = CacheSnapshot(
          key: entry.value.key,
          payload: entry.value.payload,
          fetchedAt: staleEpoch,
          ttl: entry.value.ttl,
          maxAge: entry.value.maxAge,
          tags: entry.value.tags,
        );
      }
    }

    try {
      final rows = await _persistence.getByScope(_activeScope);
      final toStale = <String>[];
      for (final row in rows) {
        final rowTags = (jsonDecode(row['tags'] as String) as List<dynamic>)
            .map((e) => e.toString());
        if (rowTags.any(tagSet.contains)) {
          toStale.add(row['cache_key'] as String);
        }
      }
      if (toStale.isNotEmpty) {
        await _persistence.markStale(toStale);
      }
    } catch (e) {
      _log.warning(
        'CacheRepository',
        'Tag invalidation failed: ${e.runtimeType}',
      );
    }

    if (generation != _generation) return;
    for (final listener in List.of(_invalidationListeners)) {
      try {
        listener(tagSet);
      } catch (_) {}
    }
  }

  /// Clears all cached entries (L1 + L2). Called on logout or "Clear cache".
  Future<void> clearAll() async {
    _generation++;
    _memory.clear();
    _inFlight.clear();
    final clearing = _mutate(() => _persistence.clear());
    _clearing = clearing;
    try {
      await clearing;
    } catch (e) {
      _log.warning('CacheRepository', 'Failed clearing cache: ${e.runtimeType}');
    } finally {
      if (identical(_clearing, clearing)) _clearing = null;
    }
  }
}
