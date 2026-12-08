import '../widgets/sure_refresh_scroll_view.dart';
import 'package:http/http.dart' as http;
import '../widgets/sure_status.dart';
import '../widgets/sure_select_field.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/account.dart';
import '../models/transaction.dart';
import '../providers/accounts_provider.dart';
import '../providers/transaction_splits_provider.dart';
import '../services/transactions_service.dart';
import '../services/cache_repository.dart';
import '../widgets/sure_app_bar_title.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/log_service.dart';
import '../widgets/money_text.dart';
import '../l10n/app_localizations.dart';
import '../utils/money_masker.dart';
import '../utils/finance_display.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final LogService _log = LogService.instance;
  final _client = http.Client();

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
  Account? _selectedAccount;
  DateTime _currentMonth = DateTime.now();
  Map<String, double?> _dailyChanges = {};
  bool _isLoading = false;
  bool _hasHistory = false;
  bool _pullRefreshing = false;
  bool _historyFailed = false;
  DateTime? _historyUpdatedAt;
  String? _displayedHistoryKey;
  int _loadRevision = 0;
  String _accountType = 'asset'; // 'asset' or 'liability'
  DateTime? _selectedDate; // Track selected date for tap interaction
  List<Transaction> _transactions = []; // Store transactions for filtering

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  Future<void> _loadInitialData() async {
    final accountsProvider = context.read<AccountsProvider>();
    final authProvider = context.read<AuthProvider>();

    final accessToken = await authProvider.getValidAccessToken();

    if (accountsProvider.accounts.isEmpty && accessToken != null) {
      await accountsProvider.fetchAccounts(
        accessToken: accessToken,
        forceSync: false,
      );
    }

    if (!mounted) return;
    if (accountsProvider.accounts.isNotEmpty) {
      // Select first account of the selected type
      final filteredAccounts = _getFilteredAccounts(accountsProvider.accounts);
      setState(() {
        _selectedAccount =
            filteredAccounts.isNotEmpty ? filteredAccounts.first : null;
      });
      if (_selectedAccount != null) {
        await _loadTransactionsForAccount();
      }
    }
  }

  List<Account> _getFilteredAccounts(List<Account> accounts) {
    if (_accountType == 'asset') {
      return accounts.where((a) => a.isAsset).toList();
    } else {
      return accounts.where((a) => a.isLiability).toList();
    }
  }

  Future<void> _loadTransactionsForAccount() async {
    final revision = ++_loadRevision;
    final account = _selectedAccount;
    if (account == null) return;
    final start = DateTime(_currentMonth.year, _currentMonth.month);
    final end = DateTime(start.year, start.month + 1, 0);
    final iso = DateFormat('yyyy-MM-dd', 'en');
    final cache = CacheRepository.instance;
    final key = 'activity:calendar:${account.id}:${iso.format(start)}';
    final generation = cache.generation;
    bool isCurrent() =>
        mounted && revision == _loadRevision && generation == cache.generation;
    setState(() {
      _isLoading = true;
      _historyFailed = false;
      if (_displayedHistoryKey != key) {
        _hasHistory = false;
        _historyUpdatedAt = null;
        _dailyChanges = {};
        _transactions = [];
      }
      _displayedHistoryKey = key;
    });
    void displayRows(List<Transaction> rows, DateTime fetchedAt) {
      _transactions = rows;
      _hasHistory = true;
      _historyUpdatedAt = fetchedAt;
      _calculateDailyChanges(rows);
    }

    try {
      final pendingToken = context.read<AuthProvider>().getValidAccessToken();
      if (!_hasHistory) {
        final snapshot = await cache.read(key, allowExpired: true);
        if (!isCurrent()) return;
        if (snapshot?.payload case final List rows) {
          try {
            displayRows(rows.map((row) =>
                Transaction.fromJson(Map<String, dynamic>.from(row as Map))).toList(),
                snapshot!.fetchedAt);
          } catch (_) {
            // A live request can replace an unreadable snapshot.
          }
        }
      }
      final token = await pendingToken;
      if (!isCurrent()) return;
      if (token == null) {
        _historyFailed = true;
        return;
      }
      final service = TransactionsService(client: _client);
      final rows = <Transaction>[];
      var page = 1;
      int lastPage;
      do {
        final response = await service.getTransactions(
          accessToken: token,
          accountId: account.id,
          startDate: iso.format(start),
          endDate: iso.format(end),
          page: page,
          perPage: 100,
        );
        if (!isCurrent()) return;
        if (response['success'] != true) {
          _historyFailed = true;
          return;
        }
        rows.addAll(response['transactions'] as List<Transaction>);
        final pagination = response['pagination'];
        lastPage = pagination is Map
            ? (pagination['total_pages'] as num?)?.toInt() ?? page
            : page;
        page++;
      } while (page <= lastPage);
      displayRows(rows, DateTime.now());
      await cache.write(key, rows.map((row) => row.toJson()).toList(),
          ttl: CacheTtls.activity, tags: const [CacheTags.transactions]);
    } catch (e) {
      if (isCurrent()) _historyFailed = true;
      _log.warning('CalendarScreen', 'History request failed with ${e.runtimeType}');
    } finally {
      if (isCurrent()) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pullToRefresh() async {
    if (_selectedAccount == null) return;
    setState(() => _pullRefreshing = true);
    try {
      await _loadTransactionsForAccount();
    } finally {
      if (mounted) setState(() => _pullRefreshing = false);
    }
  }

  void _calculateDailyChanges(List<Transaction> transactions) {
    final changes = <String, double?>{};

    _log.debug('CalendarScreen',
        'Starting to calculate daily changes for ${transactions.length} transactions');

    // A split parent's amount is carried by its children, which are cached
    // too, so counting both doubles the day. The index flags split parents
    // (`split_parent`); servers without the flag fall back to the splits this
    // device knows about.
    final splits = Provider.of<TransactionSplitsProvider?>(
      context,
      listen: false,
    );

    for (var transaction in transactions) {
      final id = transaction.id;
      if (transaction.splitParent == true) continue;
      if (id != null && splits != null && splits.isSplitParent(id)) continue;
      try {
        final date = DateTime.parse(transaction.date);
        final dateKey = DateFormat('yyyy-MM-dd').format(date);

        final amount = transactionDisplayAmount(transaction);
        if (amount == null || transaction.currency != _selectedAccount?.currency) {
          changes[dateKey] = null;
        } else if (!changes.containsKey(dateKey) || changes[dateKey] != null) {
          changes[dateKey] = (changes[dateKey] ?? 0.0) + amount;
        }
      } catch (e) {
        final sanitizedError = LogService.sanitize(e.toString());
        final errorSummary = sanitizedError.length > 120
            ? '${sanitizedError.substring(0, 120)}...'
            : sanitizedError;
        _log.error('CalendarScreen',
            'Failed to process transaction for calendar: $errorSummary');
      }
    }

    _log.info(
        'CalendarScreen', 'Final changes map has ${changes.length} entries');

    setState(() {
      _dailyChanges = changes;
    });
  }

  void _previousMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
      _selectedDate = null; // Clear selection when changing month
    });
    _loadTransactionsForAccount();
  }

  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
      _selectedDate = null; // Clear selection when changing month
    });
    _loadTransactionsForAccount();
  }

  void _onDayCellTap(DateTime date) {
    if (_selectedDate != null &&
        _selectedDate!.year == date.year &&
        _selectedDate!.month == date.month &&
        _selectedDate!.day == date.day) {
      // Second tap on same date - show transactions dialog
      _showTransactionsDialog(date);
    } else {
      // First tap - select the date
      setState(() {
        _selectedDate = date;
      });
    }
  }

  List<Transaction> _getTransactionsForDate(DateTime date) {
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    return _transactions.where((transaction) {
      if (transaction.splitParent == true) return false;
      try {
        final transactionDate = DateTime.parse(transaction.date);
        final transactionDateKey =
            DateFormat('yyyy-MM-dd').format(transactionDate);
        return transactionDateKey == dateKey;
      } catch (e) {
        return false;
      }
    }).toList();
  }

  void _showTransactionsDialog(DateTime date) {
    final transactions = _getTransactionsForDate(date);
    final formattedDate = DateFormat.yMMMd(
      Localizations.localeOf(context).toString(),
    ).format(date);
    final colorScheme = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (BuildContext context) {
        // Watch inside the dialog builder so the amounts re-mask if the user
        // toggles privacy while the dialog is open.
        final hideAmounts = context.watch<PrivacyProvider>().hidden;
        return AlertDialog(
          title: Text(
            formattedDate,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: transactions.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        _hasHistory ? l.calendarNoTransactions : l.calendarHistoryUnavailable,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: transactions.length,
                    itemBuilder: (context, index) {
                      final transaction = transactions[index];
                      return _buildTransactionTile(transaction, hideAmounts);
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.commonClose),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTransactionTile(Transaction transaction, bool hideAmounts) {
    final amount = transactionDisplayAmount(transaction);
    final trend = SureMoney.trendForAmount(amount);
    final iconData = switch (trend) {
      MoneyTrend.outflow => Icons.remove_circle,
      MoneyTrend.inflow => Icons.add_circle,
      MoneyTrend.neutral => Icons.receipt_long_outlined,
    };
    final amountColor = SureMoney.color(context, trend);

    return ListTile(
      leading: Icon(
        iconData,
        color: amountColor,
        size: 28,
      ),
      title: Text(
        transaction.name,
        style: const TextStyle(
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: transaction.notes != null && transaction.notes!.isNotEmpty
          ? Text(
              transaction.notes!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            )
          : null,
      trailing: Text(
        MoneyMasker.mask(
          amount == null ? '—' : displayMoney(context, amount, transaction.currency),
          hidden: hideAmounts,
        ),
        style: TextStyle(
          color: amountColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  double _getTotalForMonth() {
    double total = 0.0;
    final yearMonth = DateFormat('yyyy-MM').format(_currentMonth);

    _dailyChanges.forEach((date, change) {
      if (date.startsWith(yearMonth) && change != null) {
        total += change;
      }
    });

    return total;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final accountsProvider = context.watch<AccountsProvider>();
    final eligibleAccounts = _getFilteredAccounts(accountsProvider.accounts);
    final selectedId = eligibleAccounts.any((a) => a.id == _selectedAccount?.id)
        ? _selectedAccount?.id
        : null;
    final hideAmounts = context.watch<PrivacyProvider>().hidden;
    final hasNativeTotal = _hasHistory && _transactions.every(
        (row) => row.currency == _selectedAccount?.currency) &&
        _dailyChanges.values.every((change) => change != null);

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: l.calendarShortTitle,
          updatedAt: _historyUpdatedAt,
          isRefreshing: _isLoading || _pullRefreshing,
          showRefreshSpinner: !_pullRefreshing && _hasHistory,
          refreshFailed: _historyFailed && _hasHistory,
          onRetry: _historyFailed ? _loadTransactionsForAccount : null,
        ),
      ),
      body: SureRefreshScrollView.list(
        onRefresh: _pullToRefresh,
        padding: EdgeInsets.zero,
        children: [
          // Account type selector
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.calendarAccountTypeSection,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment<String>(
                      value: 'asset',
                      label: Text(l.calendarSegmentAssets),
                      icon: const Icon(Icons.account_balance_wallet),
                    ),
                    ButtonSegment<String>(
                      value: 'liability',
                      label: Text(l.calendarSegmentLiabilities),
                      icon: const Icon(Icons.credit_card),
                    ),
                  ],
                  selected: {_accountType},
                  onSelectionChanged: (Set<String> newSelection) {
                    setState(() {
                      _accountType = newSelection.first;
                      // Switch to first account of new type
                      final filteredAccounts =
                          _getFilteredAccounts(accountsProvider.accounts);
                      _hasHistory = false;
                      _isLoading = false;
                      _selectedAccount = filteredAccounts.isNotEmpty
                          ? filteredAccounts.first
                          : null;
                      _dailyChanges = {};
                      _transactions = [];
                      _selectedDate =
                          null; // Clear selection when changing account type
                    });
                    _loadTransactionsForAccount();
                  },
                ),
              ],
            ),
          ),

          // Account selector
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
            ),
            child: SureSelectField<String?>(
              value: selectedId,
              decoration: InputDecoration(
                labelText: l.calendarSelectAccount,
                prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
              ),
              items: eligibleAccounts.map((account) {
                return SureOption(
                  value: account.id,
                  label: '${account.name} (${account.currency})',
                );
              }).toList(),
              onChanged: (String? newId) {
                final newAccount =
                    eligibleAccounts.where((a) => a.id == newId).firstOrNull;
                setState(() {
                  _selectedAccount = newAccount;
                  _dailyChanges = {};
                  _transactions = [];
                  _selectedDate = null; // Clear selection when changing account
                });
                _loadTransactionsForAccount();
              },
            ),
          ),

          // Month selector
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _previousMonth,
                ),
                Text(
                  DateFormat.yMMM(
                    Localizations.localeOf(context).toString(),
                  ).format(_currentMonth),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _nextMonth,
                ),
              ],
            ),
          ),

          // Monthly total
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l.calendarNetMovements,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  MoneyMasker.mask(
                    hasNativeTotal ? _formatCurrency(_getTotalForMonth()) : '—',
                    hidden: hideAmounts,
                  ),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: !hasNativeTotal
                            ? colorScheme.onSurfaceVariant
                            : SureMoney.color(context,
                                SureMoney.trendForAmount(_getTotalForMonth())),
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
          ),

          // Calendar
          if (_isLoading && !_hasHistory) ...[
            if (!_pullRefreshing) const SureLoading(),
          ] else if (_historyFailed && !_hasHistory)
            SureStatus.loadError(onRetry: _loadTransactionsForAccount)
          else
            _buildCalendar(colorScheme, hideAmounts),
        ],
      ),
    );
  }

  Widget _buildCalendar(ColorScheme colorScheme, bool hideAmounts) {
    final firstDayOfMonth =
        DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDayOfMonth =
        DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDayOfMonth.day;
    final localeName = Localizations.localeOf(context).toString();
    final mondayFirst = !localeName.toLowerCase().startsWith('en_us');
    final startWeekday = mondayFirst
        ? firstDayOfMonth.weekday - 1 // 0 = Monday
        : firstDayOfMonth.weekday % 7; // 0 = Sunday

    // 2024-01-01 is Monday; 2024-01-07 is Sunday.
    final anchorDay = mondayFirst ? 1 : 7;
    final weekdayLabels = List.generate(
      7,
      (i) => DateFormat.E(localeName)
          .format(DateTime(2024, 1, anchorDay + i))
          .substring(0, 1)
          .toUpperCase(),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
          8, 8, 8, 8 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        children: [
          // Weekday headers
          SizedBox(
            height: 40,
            child: Row(
              children: weekdayLabels.map((day) {
                return Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // Calendar grid
          ...List.generate((daysInMonth + startWeekday + 6) ~/ 7, (weekIndex) {
            return SizedBox(
              height: 70,
              child: Row(
                children: List.generate(7, (dayIndex) {
                  final dayNumber = weekIndex * 7 + dayIndex - startWeekday + 1;

                  if (dayNumber < 1 || dayNumber > daysInMonth) {
                    return const Expanded(child: SizedBox.shrink());
                  }

                  final date = DateTime(
                      _currentMonth.year, _currentMonth.month, dayNumber);
                  final dateKey = DateFormat('yyyy-MM-dd').format(date);
                  final change = _dailyChanges[dateKey];
                  final hasChange = _dailyChanges.containsKey(dateKey);

                  return Expanded(
                    child: _buildDayCell(
                      date,
                      dayNumber,
                      change,
                      hasChange,
                      colorScheme,
                      hideAmounts,
                    ),
                  );
                }).toList(),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDayCell(DateTime date, int day, double? change, bool hasChange,
      ColorScheme colorScheme, bool hideAmounts) {
    Color? backgroundColor;
    Color? textColor;

    // Check if this date is selected
    final isSelected = _selectedDate != null &&
        _selectedDate!.year == date.year &&
        _selectedDate!.month == date.month &&
        _selectedDate!.day == date.day;

    if (change != null && change != 0) {
      textColor = SureMoney.color(context, SureMoney.trendForAmount(change));
      backgroundColor = textColor.withValues(alpha: 0.12);
    }

    return GestureDetector(
      onTap: () => _onDayCellTap(date),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: backgroundColor ?? colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).primaryColor
                : colorScheme.outlineVariant,
            width: isSelected ? 3 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                day.toString(),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: colorScheme.onSurface,
                ),
              ),
              if (hasChange) ...[
                const SizedBox(height: 2),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      MoneyMasker.mask(
                        change == null ? '—' : _formatAmount(change),
                        hidden: hideAmounts,
                      ),
                      style: TextStyle(
                        fontSize: 10,
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatAmount(double amount) {
    // Support up to 8 decimal places, but omit unnecessary trailing zeros
    final formatter = NumberFormat(
        '#,##0.########', Localizations.localeOf(context).toString());
    final sign = amount >= 0 ? '+' : '';
    return '$sign${formatter.format(amount)}';
  }

  String _formatCurrency(double amount) {
    final account = _selectedAccount;
    if (account == null) return '—';
    final value = displayMoney(context, amount, account.currency);
    return amount > 0 ? '+$value' : value;
  }
}
