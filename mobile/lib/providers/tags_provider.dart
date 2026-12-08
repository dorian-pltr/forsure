import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/transaction_tag.dart';
import '../services/cache_repository.dart';
import '../services/log_service.dart';
import '../services/tags_service.dart';

class TagsProvider with ChangeNotifier {
  final TagsService _tagsService = TagsService();
  final CacheRepository _cache = CacheRepository.instance;
  final LogService _log = LogService.instance;

  static const _cacheKey = 'ref:tags';

  List<TransactionTag> _tags = [];
  bool _isLoading = false;
  bool _isDisposed = false;
  String? _error;
  bool _hasFetched = false;
  DateTime? _lastFetchedAt;

  List<TransactionTag> get tags => List.unmodifiable(_tags);
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasFetched => _hasFetched;

  Future<void> fetchTags({
    required String accessToken,
    bool forceRefresh = false,
  }) async {
    if (_isLoading || _isDisposed) return;
    final generation = _cache.generation;
    bool isCurrent() => !_isDisposed && generation == _cache.generation;
    if (!forceRefresh &&
        _hasFetched &&
        _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) <= CacheTtls.references) {
      return;
    }

    if (_tags.isEmpty) {
      final snap = await _cache.read(_cacheKey, allowExpired: true);
      if (!isCurrent()) return;
      if (snap?.payload is List) {
        _tags = (snap!.payload as List)
            .whereType<Map>()
            .map((m) => TransactionTag.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        _hasFetched = _tags.isNotEmpty;
        _lastFetchedAt = snap.fetchedAt;
        notifyListeners();
        if (!forceRefresh && snap.isFreshAt(DateTime.now())) {
          return;
        }
      }
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _tagsService.getTags(accessToken: accessToken);

      if (!isCurrent()) return;
      if (result['success'] == true) {
        _tags = (result['tags'] as List? ?? const []).cast<TransactionTag>();
        _hasFetched = true;
        _lastFetchedAt = DateTime.now();
        unawaited(_cache.write(
          _cacheKey,
          _tags.map((t) => t.toJson()).toList(),
          ttl: CacheTtls.references,
          maxAge: CacheTtls.longMaxAge,
          tags: const [CacheTags.references],
        ));
        _log.info('TagsProvider', 'Fetched ${_tags.length} tags');
      } else {
        if (_tags.isEmpty) {
          _error = result['error'] as String?;
        }
        _log.error('TagsProvider', 'Failed to fetch tags: ${result['error']}');
      }
    } catch (e) {
      if (!isCurrent()) return;
      if (_tags.isEmpty) {
        _error = 'Failed to load tags';
      }
      _log.error('TagsProvider', 'Exception fetching tags: $e');
    } finally {
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  void clear() {
    _tags = [];
    _hasFetched = false;
    _lastFetchedAt = null;
    _error = null;
    notifyListeners();
  }
  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

}
