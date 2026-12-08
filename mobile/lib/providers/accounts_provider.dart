import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/account.dart';
import '../services/accounts_service.dart';
import '../services/balance_sheet_service.dart';
import '../services/cache_repository.dart';
import '../services/offline_storage_service.dart';
import '../services/connectivity_service.dart';
import '../services/log_service.dart';

class AccountsProvider with ChangeNotifier {
  AccountsProvider({OfflineStorageService? offlineStorage})
      : _offlineStorage = offlineStorage ?? OfflineStorageService();

  final AccountsService _accountsService = AccountsService();
  final BalanceSheetService _balanceSheetService = BalanceSheetService();
  final OfflineStorageService _offlineStorage;
  final CacheRepository _cache = CacheRepository.instance;
  final LogService _log = LogService.instance;

  static const _balanceSheetCacheKey = 'balance_sheet';

  List<Account> _accounts = [];
  bool _isLoading = false;
  bool _isInitializing = true;
  bool _isDisposed = false;
  String? _errorMessage;
  Map<String, dynamic>? _pagination;
  ConnectivityService? _connectivityService;

  // Summary / net worth data
  double? _netWorthAmount;
  double? get netWorthAmount => _netWorthAmount;
  String? _netWorthFormatted;
  String? _assetsFormatted;
  String? _liabilitiesFormatted;
  String? _familyCurrency;
  bool _isBalanceSheetStale = false;
  DateTime? _lastUpdatedAt;

  List<Account> get accounts => _accounts;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get pagination => _pagination;
  String? get netWorthFormatted => _netWorthFormatted;
  String? get assetsFormatted => _assetsFormatted;
  String? get liabilitiesFormatted => _liabilitiesFormatted;
  String? get familyCurrency => _familyCurrency;
  bool get isBalanceSheetStale => _isBalanceSheetStale;
  DateTime? get lastUpdatedAt => _lastUpdatedAt;

  List<Account> get assetAccounts {
    final assets = _accounts.where((a) => a.isAsset).toList();
    _sortAccounts(assets);
    return assets;
  }

  List<Account> get liabilityAccounts {
    final liabilities = _accounts.where((a) => a.isLiability).toList();
    _sortAccounts(liabilities);
    return liabilities;
  }

  Map<String, double> get assetTotalsByCurrency =>
      _totalsByCurrency(_accounts.where((a) => a.isAsset));

  Map<String, double> get liabilityTotalsByCurrency =>
      _totalsByCurrency(_accounts.where((a) => a.isLiability));

  Map<String, double> _totalsByCurrency(Iterable<Account> accounts) {
    final totals = <String, double>{};
    final incomplete = <String>{};
    for (final account in accounts.where((a) => !a.excludeFromReports)) {
      final amount = account.balanceAmount;
      if (amount == null) {
        incomplete.add(account.currency);
      } else {
        totals.update(account.currency, (total) => total + amount,
            ifAbsent: () => amount);
      }
    }
    totals.removeWhere((currency, _) => incomplete.contains(currency));
    return totals;
  }

  void setConnectivityService(ConnectivityService service) {
    _connectivityService = service;
  }

  void _sortAccounts(List<Account> accounts) {
    accounts.sort((a, b) {
      // 1. Sort by account type
      int typeComparison = a.accountType.compareTo(b.accountType);
      if (typeComparison != 0) return typeComparison;

      // 2. Sort by currency
      int currencyComparison = a.currency.compareTo(b.currency);
      if (currencyComparison != 0) return currencyComparison;

      // 3. Sort by balance (descending - highest first)
      int balanceComparison = b.balanceAsDouble.compareTo(a.balanceAsDouble);
      if (balanceComparison != 0) return balanceComparison;

      // 4. Sort by name
      return a.name.compareTo(b.name);
    });
  }

  Future<List<Account>> hydrateLocal() async {
    final generation = _cache.generation;
    List<Account> cached;
    try {
      cached = await _offlineStorage.getAccounts();
    } catch (error) {
      _log.warning('AccountsProvider', 'Cache unavailable: ${error.runtimeType}');
      cached = [];
    }
    if (_isDisposed || generation != _cache.generation) return [];
    if (cached.isNotEmpty) {
      _accounts = cached;
      _isInitializing = false;
    }
    if (_netWorthFormatted == null) await _hydrateBalanceSheetFromCache();
    if (!_isDisposed && generation == _cache.generation &&
        (_accounts.isNotEmpty || _netWorthFormatted != null)) {
      notifyListeners();
    }
    return cached;
  }

  /// Fetch accounts (offline-first approach)
  Future<bool> fetchAccounts({
    required String? accessToken,
    bool forceSync = false,
  }) async {
    if (_isDisposed) return false;
    final generation = _cache.generation;
    bool isCurrent() => !_isDisposed && generation == _cache.generation;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Always load from local storage first for instant display
      final cachedAccounts = await hydrateLocal();
      if (!isCurrent()) return false;

      // If online and (force sync, no cached data, or a cache that may be the
      // truncated first page older versions saved), fetch from server
      final isOnline = _connectivityService?.isOnline ?? false;
      final maybeTruncated =
          cachedAccounts.length == AccountsService.legacyPageSize;
      if (isOnline && accessToken != null &&
          (forceSync || cachedAccounts.isEmpty || maybeTruncated)) {
        final result = await _accountsService.getAllAccounts(
          accessToken: accessToken,
          cancelled: () => !isCurrent(),
        );
        if (!isCurrent()) return false;

        if (result['success'] == true && result.containsKey('accounts')) {
          final serverAccounts =
              (result['accounts'] as List<dynamic>?)?.cast<Account>() ?? [];
          _pagination = result['pagination'] as Map<String, dynamic>?;

          // Save to local cache
          await _offlineStorage.replaceAccounts(serverAccounts);
          if (!isCurrent()) return false;

          // Update in-memory accounts
          _accounts = serverAccounts;
          _lastUpdatedAt = DateTime.now();
          _errorMessage = null;
        } else {
          _errorMessage =
              result['error'] as String? ?? 'Failed to fetch accounts';
        }
      } else if ((!isOnline || accessToken == null) && _accounts.isEmpty) {
        _errorMessage =
            'You are offline. Please connect to the internet to load accounts.';
      }

      // Fetch balance sheet independently — works even with cached accounts
      if (isOnline && accessToken != null) {
        await _fetchBalanceSheet(accessToken, isCurrent);
        if (!isCurrent()) return false;
      }

      _isLoading = false;
      _isInitializing = false;
      notifyListeners();
      return _accounts.isNotEmpty;
    } catch (e) {
      if (!isCurrent()) return false;
      _log.error(
        'AccountsProvider',
        'fetchAccounts failed with ${e.runtimeType}',
      );
      // If we have cached accounts, show them even if sync fails
      if (_accounts.isEmpty) {
        // Provide more specific error messages based on exception type
        if (e is SocketException) {
          _errorMessage =
              'Network error. Please check your internet connection and try again.';
        } else if (e is TimeoutException) {
          _errorMessage =
              'Request timed out. Please check your connection and try again.';
        } else if (e is FormatException) {
          _errorMessage = 'Server response error. Please try again later.';
        } else if (e.toString().contains('401') ||
            e.toString().contains('unauthorized')) {
          _errorMessage = 'unauthorized';
        } else if (e.toString().contains('HandshakeException') ||
            e.toString().contains('certificate') ||
            e.toString().contains('SSL')) {
          _errorMessage =
              'Secure connection error. Please check your internet connection and try again.';
        } else {
          _errorMessage = 'Something went wrong. Please try again.';
        }
      }
      _isLoading = false;
      _isInitializing = false;
      notifyListeners();
      return _accounts.isNotEmpty;
    }
  }

  /// Fetches balance sheet data and updates formatted net worth, assets,
  /// and liabilities values for display. On failure, marks the existing
  /// values as stale rather than clearing them.
  Future<void> _fetchBalanceSheet(
      String accessToken, bool Function() isCurrent) async {
    try {
      final result =
          await _balanceSheetService.getBalanceSheet(accessToken: accessToken);
      if (!isCurrent()) return;
      if (result['success'] == true) {
        _applyBalanceSheetPayload(result);
        _isBalanceSheetStale = false;
        _lastUpdatedAt = DateTime.now();
        await _cache.write(
          _balanceSheetCacheKey,
          {
            'currency': result['currency'],
            'net_worth': result['net_worth'],
            'assets': result['assets'],
            'liabilities': result['liabilities'],
          },
          ttl: CacheTtls.balanceSheet,
          tags: const [CacheTags.accounts, CacheTags.transactions],
        );
      } else {
        // Keep existing values but mark as stale
        if (_netWorthFormatted != null) {
          _isBalanceSheetStale = true;
        }
      }
    } catch (e) {
      _log.error(
        'AccountsProvider',
        'Balance sheet fetch failed with ${e.runtimeType}',
      );
      // Keep existing values but mark as stale
      if (_netWorthFormatted != null) {
        _isBalanceSheetStale = true;
      }
    }
  }

  void _applyBalanceSheetPayload(Map<String, dynamic> data) {
    _familyCurrency = data['currency'] as String?;
    final netWorth = data['net_worth'] as Map<String, dynamic>?;
    final assets = data['assets'] as Map<String, dynamic>?;
    final liabilities = data['liabilities'] as Map<String, dynamic>?;
    _netWorthAmount = double.tryParse(netWorth?['amount']?.toString() ?? '');
    _netWorthFormatted = netWorth?['formatted'] as String?;
    _assetsFormatted = assets?['formatted'] as String?;
    _liabilitiesFormatted = liabilities?['formatted'] as String?;
  }

  Future<void> _hydrateBalanceSheetFromCache() async {
    final snap = await _cache.read(_balanceSheetCacheKey, allowExpired: true);
    if (snap?.payload is Map) {
      _applyBalanceSheetPayload(
          Map<String, dynamic>.from(snap!.payload as Map));
      _isBalanceSheetStale = !snap.isFreshAt(DateTime.now(),
          currentTtl: CacheTtls.balanceSheet);
      _lastUpdatedAt ??= snap.fetchedAt;
    }
  }

  void clearAccounts() {
    _accounts = [];
    _pagination = null;
    _errorMessage = null;
    _isInitializing = true;
    _netWorthAmount = null;
    _netWorthFormatted = null;
    _assetsFormatted = null;
    _liabilitiesFormatted = null;
    _familyCurrency = null;
    _isBalanceSheetStale = false;
    _lastUpdatedAt = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
