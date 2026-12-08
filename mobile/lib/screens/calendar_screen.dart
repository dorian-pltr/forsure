import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/account.dart';
import '../models/offline_transaction.dart';
import '../models/transaction.dart';
import '../providers/accounts_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../providers/transaction_splits_provider.dart';
import '../services/cache_repository.dart';
import '../services/log_service.dart';
import '../services/transactions_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/amount_parser.dart';
import '../utils/money_masker.dart';
import '../utils/split_math.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_refresh_scroll_view.dart';
import '../widgets/sure_segmented_control.dart';
import '../widgets/sure_select_field.dart';
import '../widgets/sure_status.dart';
import '../widgets/transaction_list_rows.dart';
import 'transaction_edit_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.service});

  final TransactionsService? service;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

enum _AccountType { asset, liability }

typedef _CalendarDay = ({
  List<Transaction> rows,
  BigInt? total,
  DateTime? updatedAt,
  bool refreshFailed,
});

class _CalendarScreenState extends State<CalendarScreen> {
  final _client = http.Client();
  late final _service = widget.service ?? TransactionsService(client: _client);
  final _cache = CacheRepository.instance;
  final _iso = DateFormat('yyyy-MM-dd', 'en');
  Account? _selectedAccount;
  DateTime _currentMonth = DateUtils.dateOnly(DateTime.now());
  _AccountType _accountType = _AccountType.asset;
  int? _selectedDay;
  Map<int, List<Transaction>> _days = {};
  Map<int, BigInt?> _totals = {};
  bool _isLoadingAccounts = true;
  bool _isLoading = false;
  bool _hasHistory = false;
  bool _pullRefreshing = false;
  bool _historyFailed = false;
  DateTime? _historyUpdatedAt;
  String? _displayedHistoryKey;
  int _loadRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadAccounts();
    });
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  List<Account> _eligibleAccounts(List<Account> accounts) => accounts
      .where((account) => _accountType == _AccountType.asset
          ? account.isAsset
          : account.isLiability)
      .toList();

  Future<void> _loadAccounts() async {
    final accounts = context.read<AccountsProvider>();
    final auth = context.read<AuthProvider>();
    if (!_isLoadingAccounts) setState(() => _isLoadingAccounts = true);

    if (accounts.accounts.isEmpty) await accounts.hydrateLocal();
    if (!mounted) return;
    if (accounts.accounts.isEmpty) {
      final token = await auth.getValidAccessToken();
      if (!mounted) return;
      if (token != null) await accounts.fetchAccounts(accessToken: token);
    }
    if (!mounted) return;

    setState(() => _isLoadingAccounts = false);
    if (_selectedAccount == null) {
      _selectAccount(_eligibleAccounts(accounts.accounts).firstOrNull);
    }
  }

  void _selectAccount(Account? account) {
    if (account?.id == _selectedAccount?.id) return;
    setState(() {
      _selectedAccount = account;
      _selectedDay = null;
      _loadRevision++;
      _isLoading = false;
      _historyFailed = false;
      _hasHistory = false;
      _historyUpdatedAt = null;
      _displayedHistoryKey = null;
      _days = {};
      _totals = {};
    });
    if (account != null) _loadHistory();
  }

  Future<void> _loadHistory({bool forceRefresh = false}) async {
    final account = _selectedAccount;
    if (account == null) return;
    final auth = context.read<AuthProvider>();
    final revision = ++_loadRevision;
    final generation = _cache.generation;
    final start = DateTime(_currentMonth.year, _currentMonth.month);
    final end = DateTime(start.year, start.month + 1, 0);
    final key = 'activity:calendar:${account.id}:${_iso.format(start)}';
    bool isCurrent() =>
        mounted && revision == _loadRevision && generation == _cache.generation;

    setState(() {
      _isLoading = true;
      _historyFailed = false;
      if (_displayedHistoryKey != key) {
        _hasHistory = false;
        _historyUpdatedAt = null;
        _days = {};
        _totals = {};
      }
      _displayedHistoryKey = key;
    });

    try {
      if (!_hasHistory) {
        final snapshot = await _cache.read(key, allowExpired: true);
        if (!isCurrent()) return;
        if (snapshot != null && snapshot.payload is List) {
          try {
            final rows = (snapshot.payload as List)
                .map((row) =>
                    Transaction.fromJson(Map<String, dynamic>.from(row as Map)))
                .toList();
            _showHistory(rows, account, start, snapshot.fetchedAt);
            if (!forceRefresh &&
                snapshot.isFreshAt(DateTime.now(),
                    currentTtl: CacheTtls.activity)) {
              return;
            }
          } catch (_) {
            // A live request can replace an unreadable snapshot.
          }
        }
      }
      final token = await auth.getValidAccessToken();
      if (!isCurrent()) return;
      if (token == null) {
        _historyFailed = true;
        return;
      }
      final rows = <Transaction>[];
      var page = 1;
      int totalPages;
      do {
        final result = await _service.getTransactions(
          accessToken: token,
          accountId: account.id,
          startDate: _iso.format(start),
          endDate: _iso.format(end),
          page: page,
          perPage: 100,
        );
        if (!isCurrent()) return;
        if (result['success'] != true) {
          _historyFailed = true;
          return;
        }
        rows.addAll(result['transactions'] as List<Transaction>);
        final pagination = result['pagination'];
        totalPages = pagination is Map
            ? (pagination['total_pages'] as num?)?.toInt() ?? page
            : page;
        page++;
      } while (page <= totalPages);

      _showHistory(rows, account, start, DateTime.now());
      await _cache.write(key, rows.map((row) => row.toJson()).toList(),
          ttl: CacheTtls.activity, tags: const [CacheTags.transactions]);
    } catch (e) {
      if (isCurrent()) _historyFailed = true;
      LogService.instance.warning(
          'CalendarScreen', 'History request failed with ${e.runtimeType}');
    } finally {
      if (isCurrent()) setState(() => _isLoading = false);
    }
  }

  void _showHistory(List<Transaction> rows, Account account, DateTime month,
      DateTime fetchedAt) {
    final splits = context.read<TransactionSplitsProvider?>();
    final days = <int, List<Transaction>>{};
    for (final row in rows) {
      final date = DateTime.tryParse(row.date);
      if (date == null ||
          date.year != month.year ||
          date.month != month.month) {
        continue;
      }
      if (row.accountId.isNotEmpty && row.accountId != account.id) continue;
      final id = row.id;
      // A split parent's amount is represented by its children in the calendar.
      if (row.splitParent == true ||
          (id != null && splits?.isSplitParent(id) == true)) {
        continue;
      }
      (days[date.day] ??= []).add(row);
    }
    setState(() {
      _days = days;
      _totals = {
        for (final entry in days.entries)
          entry.key: _net(entry.value, account.currency)
      };
      _hasHistory = true;
      _historyUpdatedAt = fetchedAt;
    });
  }

  static BigInt? _net(List<Transaction> rows, String currency) {
    var sum = BigInt.zero;
    for (final row in rows) {
      if (row.currency != currency) return null;
      final raw = row.amountDecimal;
      BigInt? units;
      try {
        units = raw == null ? null : SplitMath.parseUnits(raw);
        units ??= SplitMath.parseUnits(
            AmountParser.canonicalize(row.amount, locale: 'en'));
      } on FormatException {
        return null;
      }
      if (units == null) return null;
      sum += row.isIncome ? units.abs() : -units.abs();
    }
    return sum;
  }

  BigInt? get _monthlyTotal {
    if (_totals.isEmpty || _totals.values.contains(null)) return null;
    return _totals.values
        .whereType<BigInt>()
        .fold<BigInt>(BigInt.zero, (sum, day) => sum + day);
  }

  Future<void> _pullToRefresh() async {
    if (_pullRefreshing) return;
    setState(() => _pullRefreshing = true);
    try {
      if (_selectedAccount != null) {
        await _loadHistory(forceRefresh: true);
      } else {
        await _loadAccounts();
      }
    } finally {
      if (mounted) setState(() => _pullRefreshing = false);
    }
  }

  void _moveMonth(int offset) {
    setState(() {
      _currentMonth =
          DateTime(_currentMonth.year, _currentMonth.month + offset);
      _selectedDay = null;
    });
    _loadHistory();
  }

  _CalendarDay _dayData(int day) => (
        rows: _days[day] ?? const <Transaction>[],
        total: _totals[day],
        updatedAt: _historyUpdatedAt,
        refreshFailed: _historyFailed,
      );

  void _openDay(DateTime date, Account account) {
    final day = date.day;
    final generation = _cache.generation;
    setState(() => _selectedDay = day);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _CalendarDayScreen(
        date: date,
        account: account,
        initial: _dayData(day),
        onRefresh: () async {
          if (!mounted || generation != _cache.generation) return null;
          await _loadHistory(forceRefresh: true);
          if (!mounted || generation != _cache.generation) return null;
          return _dayData(day);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accounts = context.watch<AccountsProvider>();
    final eligible = _eligibleAccounts(accounts.accounts);
    final account = _selectedAccount;
    final hideAmounts = context.watch<PrivacyProvider>().hidden;
    final material = MaterialLocalizations.of(context);
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: l.calendarShortTitle,
          updatedAt: _historyUpdatedAt,
          isRefreshing: _isLoading || _isLoadingAccounts || _pullRefreshing,
          showRefreshSpinner: !_pullRefreshing && _hasHistory,
          refreshFailed: _historyFailed && _hasHistory,
          onRetry: () => _loadHistory(forceRefresh: true),
        ),
      ),
      body: SureRefreshScrollView.list(
        onRefresh: _pullToRefresh,
        padding: EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.md,
            SureSpacing.xl,
            SureSpacing.xl + MediaQuery.paddingOf(context).bottom),
        children: [
          Semantics(
            label: l.calendarAccountTypeSection,
            child: SureSegmentedControl<_AccountType>(
              segments: [
                SureSegment(
                    value: _AccountType.asset, label: l.calendarSegmentAssets),
                SureSegment(
                    value: _AccountType.liability,
                    label: l.calendarSegmentLiabilities),
              ],
              selected: _accountType,
              onChanged: (type) {
                if (type == _accountType) return;
                setState(() => _accountType = type);
                _selectAccount(
                    _eligibleAccounts(accounts.accounts).firstOrNull);
              },
            ),
          ),
          if (eligible.isNotEmpty) ...[
            const SizedBox(height: SureSpacing.md),
            SureSelectField<String?>(
              value: eligible.any((option) => option.id == account?.id)
                  ? account?.id
                  : null,
              decoration: InputDecoration(
                labelText: l.calendarSelectAccount,
                floatingLabelBehavior: FloatingLabelBehavior.never,
                prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                isDense: true,
              ),
              items: [
                for (final option in eligible)
                  SureOption(
                      value: option.id,
                      label: '${option.name} · ${option.currency}'),
              ],
              onChanged: (id) => _selectAccount(
                  eligible.where((option) => option.id == id).firstOrNull),
            ),
          ],
          const SizedBox(height: SureSpacing.lg),
          SureCard(
            padding: const EdgeInsets.all(SureSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: material.previousMonthTooltip,
                      icon: const Icon(Icons.chevron_left),
                      onPressed: account == null ? null : () => _moveMonth(-1),
                    ),
                    Expanded(
                      child: Text(
                          _capitalized(DateFormat.yMMMM(l.localeName)
                              .format(_currentMonth)),
                          style: theme.titleMedium,
                          textAlign: TextAlign.center),
                    ),
                    IconButton(
                      tooltip: material.nextMonthTooltip,
                      icon: const Icon(Icons.chevron_right),
                      onPressed: account == null ? null : () => _moveMonth(1),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(SureSpacing.md,
                      SureSpacing.xs, SureSpacing.md, SureSpacing.lg),
                  child: _NetMovements(
                      total: _monthlyTotal,
                      currency: account?.currency ?? '',
                      hidden: hideAmounts),
                ),
                if (_hasHistory && account != null)
                  _buildCalendar(account, hideAmounts)
                else if (_isLoading || _isLoadingAccounts) ...[
                  if (!_pullRefreshing) const SureLoading(),
                ] else if (_historyFailed ||
                    (accounts.accounts.isEmpty &&
                        accounts.errorMessage != null))
                  SureStatus.loadError(
                      onRetry: account == null
                          ? _loadAccounts
                          : () => _loadHistory(forceRefresh: true))
                else
                  SureStatus(
                      title: l.dashboardNoAccounts,
                      icon: Icons.account_balance_wallet_outlined),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(Account account, bool hideAmounts) {
    final first = DateTime(_currentMonth.year, _currentMonth.month);
    final dayCount = DateUtils.getDaysInMonth(first.year, first.month);
    final weekStart = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final offset = (first.weekday % 7 - weekStart + 7) % 7;
    final locale = AppLocalizations.of(context).localeName;
    final weekdayFormat = DateFormat.E(locale);
    final weekHeight =
        math.max(44.0, MediaQuery.textScalerOf(context).scale(42));
    final palette = SureColors.of(context).palette;
    final labels = Theme.of(context)
        .textTheme
        .labelSmall
        ?.copyWith(color: palette.textSecondary);
    final number = NumberFormat.decimalPattern(locale)
      ..minimumFractionDigits = SplitMath.currencyDecimals(account.currency)
      ..maximumFractionDigits = math.max(
          SplitMath.scale, SplitMath.currencyDecimals(account.currency));

    return Column(
      children: [
        Row(children: [
          for (var index = 0; index < 7; index++)
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                    weekdayFormat
                        .format(DateTime(2024, 1, 7 + weekStart + index)),
                    style: labels),
              ),
            ),
        ]),
        const SizedBox(height: SureSpacing.xs),
        for (var start = 1 - offset; start <= dayCount; start += 7)
          SizedBox(
            height: weekHeight,
            child: Row(children: [
              for (var day = start; day < start + 7; day++)
                Expanded(
                  child: day < 1 || day > dayCount
                      ? const SizedBox.shrink()
                      : _dayCell(DateTime(first.year, first.month, day),
                          account, number, hideAmounts),
                ),
            ]),
          ),
      ],
    );
  }

  Widget _dayCell(
      DateTime date, Account account, NumberFormat number, bool hidden) {
    final palette = SureColors.of(context).palette;
    final day = date.day;
    final selected = _selectedDay == day;
    final units = _totals[day];
    final hasEntries = _totals.containsKey(day);
    final visibleValue = units == null
        ? null
        : hidden
            ? units.sign
            : units.toDouble() / math.pow(10, SplitMath.scale);
    final compact = visibleValue == null
        ? '—'
        : '${visibleValue > 0 ? '+' : ''}${number.format(visibleValue)}';
    final amount = hasEntries ? MoneyMasker.mask(compact, hidden: hidden) : '';
    final locale = AppLocalizations.of(context).localeName;
    final spokenAmount = hasEntries
        ? _formatTotal(units, account.currency, locale, hidden)
        : null;
    final style = Theme.of(context).textTheme;
    void onTap() => _openDay(date, account);
    final radius = BorderRadius.circular(SureTokens.radiusMd);
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Semantics(
        key: ValueKey(date),
        button: true,
        selected: selected,
        label: [
          DateFormat.yMMMMEEEEd(locale).format(date),
          if (spokenAmount != null) spokenAmount
        ].join(', '),
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? palette.link.withValues(alpha: .10) : null,
              borderRadius: radius,
              border: selected ? Border.all(color: palette.link) : null,
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('$day', style: style.labelLarge))),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MoneyText(amount,
                            trend: _trend(units), style: style.labelSmall),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarDayScreen extends StatefulWidget {
  const _CalendarDayScreen(
      {required this.date,
      required this.account,
      required this.initial,
      required this.onRefresh});

  final DateTime date;
  final Account account;
  final _CalendarDay initial;
  final Future<_CalendarDay?> Function() onRefresh;

  @override
  State<_CalendarDayScreen> createState() => _CalendarDayScreenState();
}

class _CalendarDayScreenState extends State<_CalendarDayScreen> {
  late _CalendarDay _day = widget.initial;
  Future<void>? _refreshTask;
  bool _isRefreshing = false;
  bool _pullRefreshing = false;

  Future<void> _reload({bool fromPull = false}) =>
      _refreshTask ??= _refresh(fromPull: fromPull).whenComplete(() {
        _refreshTask = null;
      });

  Future<void> _refresh({required bool fromPull}) async {
    setState(() {
      _isRefreshing = true;
      _pullRefreshing = fromPull;
    });
    try {
      final day = await widget.onRefresh();
      if (mounted && day != null) _day = day;
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _pullRefreshing = false;
        });
      }
    }
  }

  Future<void> _openTransaction(Transaction transaction, String id) async {
    final updated = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => TransactionEditScreen(
        transaction:
            OfflineTransaction.fromTransaction(transaction, localId: id),
      ),
    ));
    if (updated != true) return;
    await _refreshTask;
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: _capitalized(
              DateFormat.MMMMEEEEd(l.localeName).format(widget.date)),
          contextLabel: widget.account.name,
          updatedAt: _day.updatedAt,
          isRefreshing: _isRefreshing,
          showRefreshSpinner: !_pullRefreshing,
          refreshFailed: _day.refreshFailed,
          onRetry: _reload,
        ),
      ),
      body: SureRefreshScrollView.list(
        onRefresh: () => _reload(fromPull: true),
        padding: EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.md,
            SureSpacing.xl,
            SureSpacing.xl + MediaQuery.paddingOf(context).bottom),
        children: [
          SureCard(
              child: _NetMovements(
                  total: _day.total,
                  currency: widget.account.currency,
                  hidden: hidden)),
          const SizedBox(height: SureSpacing.lg),
          if (_day.rows.isEmpty)
            SureStatus(
                title: l.calendarNoTransactions,
                icon: Icons.receipt_long_outlined)
          else
            SureListGroup(
              children: [
                for (final row in _day.rows)
                  TransactionListRow(
                    transaction: row,
                    subtitle: row.categoryName ?? '',
                    hideAmounts: hidden,
                    onTap: (row.id?.isNotEmpty ?? false)
                        ? () => _openTransaction(row, row.id!)
                        : null,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _NetMovements extends StatelessWidget {
  const _NetMovements(
      {required this.total, required this.currency, required this.hidden});

  final BigInt? total;
  final String currency;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: SureSpacing.md,
      runSpacing: SureSpacing.xs,
      children: [
        Text(l.calendarNetMovements,
            style: theme.bodyMedium?.copyWith(color: palette.textSecondary)),
        MoneyText(_formatTotal(total, currency, l.localeName, hidden),
            trend: _trend(total),
            style: theme.titleMedium
                ?.copyWith(fontWeight: SureTokens.weightSemibold)),
      ],
    );
  }
}

String _capitalized(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

MoneyTrend _trend(BigInt? units) => units == null || units == BigInt.zero
    ? MoneyTrend.neutral
    : units.isNegative
        ? MoneyTrend.outflow
        : MoneyTrend.inflow;

String _formatTotal(
    BigInt? units, String currency, String locale, bool hidden) {
  if (units == null) return '—';
  final visibleUnits = hidden
      ? BigInt.from(units.sign) * BigInt.from(10).pow(SplitMath.scale)
      : units;
  final value = SplitMath.formatMoney(visibleUnits, currency,
      decimals: SplitMath.currencyDecimals(currency), locale: locale);
  return MoneyMasker.mask('${units > BigInt.zero ? '+' : ''}$value',
      hidden: hidden);
}
