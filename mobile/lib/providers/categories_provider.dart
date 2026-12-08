import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/category.dart' as models;
import '../services/cache_repository.dart';
import '../services/categories_service.dart';
import '../services/log_service.dart';

class CategoriesProvider with ChangeNotifier {
  final CategoriesService _categoriesService = CategoriesService();
  final CacheRepository _cache = CacheRepository.instance;
  final LogService _log = LogService.instance;

  static const _cacheKey = 'ref:categories';

  List<models.Category> _categories = [];
  bool _isLoading = false;
  bool _isDisposed = false;
  String? _error;
  bool _hasFetched = false;
  DateTime? _lastFetchedAt;

  List<models.Category> get categories => List.unmodifiable(_categories);
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasFetched => _hasFetched;

  Future<void> fetchCategories({required String accessToken}) async {
    if (_isLoading || _isDisposed) return;
    final generation = _cache.generation;
    bool isCurrent() => !_isDisposed && generation == _cache.generation;
    if (_hasFetched &&
        _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) <= CacheTtls.references) {
      return;
    }

    if (_categories.isEmpty) {
      final snap = await _cache.read(_cacheKey, allowExpired: true);
      if (!isCurrent()) return;
      if (snap?.payload is List) {
        _categories = (snap!.payload as List)
            .whereType<Map>()
            .map((m) => models.Category.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        _hasFetched = _categories.isNotEmpty;
        _lastFetchedAt = snap.fetchedAt;
        notifyListeners();
        if (snap.isFreshAt(DateTime.now())) {
          return;
        }
      }
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _categoriesService.getCategories(
        accessToken: accessToken,
        perPage: 100,
      );

      if (!isCurrent()) return;
      if (result['success'] == true) {
        _categories = result['categories'] as List<models.Category>;
        _hasFetched = true;
        _lastFetchedAt = DateTime.now();
        unawaited(_cache.write(
          _cacheKey,
          _categories.map((c) => c.toJson()).toList(),
          ttl: CacheTtls.references,
          maxAge: CacheTtls.longMaxAge,
          tags: const [CacheTags.references],
        ));
        _log.info('CategoriesProvider', 'Fetched ${_categories.length} categories');
      } else {
        if (_categories.isEmpty) {
          _error = result['error'] as String?;
        }
        _log.error('CategoriesProvider', 'Failed to fetch categories: ${result['error']}');
      }
    } catch (e) {
      if (!isCurrent()) return;
      if (_categories.isEmpty) {
        _error = 'Failed to load categories';
      }
      _log.error('CategoriesProvider', 'Exception fetching categories: $e');
    } finally {
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  void clear() {
    _categories = [];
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
