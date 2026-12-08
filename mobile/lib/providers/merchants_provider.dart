import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/merchant.dart';
import '../services/cache_repository.dart';
import '../services/log_service.dart';
import '../services/merchants_service.dart';

class MerchantsProvider with ChangeNotifier {
  final MerchantsService _merchantsService = MerchantsService();
  final CacheRepository _cache = CacheRepository.instance;
  final LogService _log = LogService.instance;

  static const _cacheKey = 'ref:merchants';

  List<Merchant> _merchants = [];
  bool _isLoading = false;
  bool _isDisposed = false;
  String? _error;
  bool _hasFetched = false;
  DateTime? _lastFetchedAt;

  List<Merchant> get merchants => List.unmodifiable(_merchants);
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasFetched => _hasFetched;

  Future<void> fetchMerchants({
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

    if (_merchants.isEmpty) {
      final snap = await _cache.read(_cacheKey, allowExpired: true);
      if (!isCurrent()) return;
      if (snap?.payload is List) {
        _merchants = (snap!.payload as List)
            .whereType<Map>()
            .map((m) => Merchant.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        _hasFetched = _merchants.isNotEmpty;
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
      final result = await _merchantsService.getMerchants(
        accessToken: accessToken,
      );

      if (!isCurrent()) return;
      if (result['success'] == true) {
        _merchants =
            (result['merchants'] as List? ?? const []).cast<Merchant>();
        _hasFetched = true;
        _lastFetchedAt = DateTime.now();
        unawaited(_cache.write(
          _cacheKey,
          _merchants.map((m) => m.toJson()).toList(),
          ttl: CacheTtls.references,
          maxAge: CacheTtls.longMaxAge,
          tags: const [CacheTags.references],
        ));
        _log.info(
          'MerchantsProvider',
          'Fetched ${_merchants.length} merchants',
        );
      } else {
        if (_merchants.isEmpty) {
          _error = result['error'] as String?;
        }
        _log.error('MerchantsProvider', 'Failed to fetch merchants: ${result['error']}');
      }
    } catch (e) {
      if (!isCurrent()) return;
      if (_merchants.isEmpty) {
        _error = 'Failed to load merchants';
      }
      _log.error('MerchantsProvider', 'Exception fetching merchants: $e');
    } finally {
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  void clear() {
    _merchants = [];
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
