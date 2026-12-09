import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/fee_analysis.dart';
import '../models/portfolio_history.dart';
import '../providers/accounts_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/api_config.dart';
import '../services/fee_analysis_engine.dart';
import '../services/forsure_state_sync.dart';
import '../services/investments_service.dart';
import '../services/portfolio_reader.dart';
import '../services/portfolio_report.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/money_masker.dart';
import '../widgets/fee_drag_chart.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_chip.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_segmented_control.dart';
import '../widgets/sure_status.dart';

enum _FeeTab { real, ongoing, drag }

enum _FeePeriod { oneMonth, ytd, oneYear, all }

/// 100% client-side Fee Analyzer: aggregates actual trading & bank fees,
/// scans ongoing ETF TERs + wrapper fees, and simulates compounded fee drag.
class FeeAnalyzerScreen extends StatefulWidget {
  const FeeAnalyzerScreen({
    super.key,
    this.investmentsService,
    this.storage,
    this.initialWallets,
    this.initialRealFees,
    this.currency,
  });

  final InvestmentsService? investmentsService;
  final FeeConfigStorage? storage;
  final List<InvestmentAccount>? initialWallets;
  final RealFeesSummary? initialRealFees;
  final String? currency;

  @override
  State<FeeAnalyzerScreen> createState() => _FeeAnalyzerScreenState();
}

class _FeeAnalyzerScreenState extends State<FeeAnalyzerScreen> {
  late final InvestmentsService _investmentsService =
      widget.investmentsService ?? InvestmentsService();
  final http.Client _http = http.Client();

  _FeeTab _tab = _FeeTab.real;
  _FeePeriod _period = _FeePeriod.oneYear;

  FeeRateConfig _config = const FeeRateConfig();
  FeeConfigStorage? _storage;

  List<InvestmentAccount> _wallets = const [];
  RealFeesSummary? _realFees;
  String _currency = 'EUR';

  bool _loadingWallets = false;
  bool _loadingRealFees = false;
  bool _realFeesError = false;
  DateTime? _updatedAt;

  // Fee Drag simulation parameters
  double _targetFeeRate = 0.0020; // 0.20%
  double _grossReturn = 0.075; // 7.5%
  double _monthlyContribution = 500;
  int _dragHorizon = 30;
  final double _fireTarget = 600000;

  @override
  void initState() {
    super.initState();
    _wallets = widget.initialWallets ?? const [];
    _realFees = widget.initialRealFees;
    if (widget.currency != null) _currency = widget.currency!;
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    _http.close();
    if (widget.investmentsService == null) _investmentsService.close();
    super.dispose();
  }

  FeeConfigStorage? _resolveStorage() {
    if (widget.storage != null) return widget.storage;
    try {
      final auth = context.read<AuthProvider>();
      final id = auth.user?.id;
      if (id == null || id.isEmpty) return null;
      return FeeConfigStorage('${ApiConfig.baseUrl}.$id');
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _initialize() async {
    if (!mounted) return;
    _storage = _resolveStorage();
    if (widget.currency == null) {
      try {
        final ap = context.read<AccountsProvider>();
        if (ap.familyCurrency != null && ap.familyCurrency!.isNotEmpty) {
          _currency = ap.familyCurrency!;
        }
      } on ProviderNotFoundException {
        // Ignore in isolated widget tests.
      }
    }

    final loadedConfig = await _storage?.load();
    if (!mounted) return;
    if (loadedConfig != null) {
      setState(() => _config = loadedConfig);
    }
    if (widget.storage == null && mounted) {
      unawaited(_syncFeeConfigWithRemote());
    }

    if (widget.initialWallets == null) {
      await _loadWallets();
    }
    if (widget.initialRealFees == null) {
      await _loadRealFees();
    }
  }

  Future<void> _syncFeeConfigWithRemote() async {
    try {
      final token = await _accessToken();
      if (token == null || !mounted) return;
      final remote = await ForSureStateSync.instance
          .fetchState(accessToken: token);
      if (remote == null || !mounted) return;
      final localEmpty = _config.securityTerOverrides.isEmpty &&
          _config.accountWrapperFees.isEmpty;
      final remoteHasData =
          remote.feeConfig.securityTerOverrides.isNotEmpty ||
              remote.feeConfig.accountWrapperFees.isNotEmpty;
      if (localEmpty && remoteHasData) {
        setState(() => _config = remote.feeConfig);
        await _storage?.save(remote.feeConfig);
      } else if (!localEmpty && !remoteHasData) {
        await ForSureStateSync.instance.pushPatch(
          accessToken: token,
          feeConfig: _config,
        );
      }
    } catch (_) {
      // Optional server sync never blocks local fee settings.
    }
  }

  Future<String?> _accessToken() async {
    try {
      return await context.read<AuthProvider>().getValidAccessToken();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _loadWallets() async {
    final token = await _accessToken();
    if (token == null || !mounted) return;
    setState(() => _loadingWallets = true);
    try {
      final wallets = await _investmentsService.positions(token);
      if (!mounted) return;
      setState(() {
        _wallets = wallets;
        if (widget.currency == null && wallets.isNotEmpty) {
          _currency = wallets.first.account.currency;
        }
      });
    } catch (_) {
      // Ongoing tab falls back gracefully if positions cannot load.
    } finally {
      if (mounted) setState(() => _loadingWallets = false);
    }
  }

  (DateTime?, DateTime) _periodRange() {
    final today = dayOf(DateTime.now());
    return switch (_period) {
      _FeePeriod.oneMonth => (today.subtract(const Duration(days: 30)), today),
      _FeePeriod.ytd => (DateTime.utc(today.year, 1, 1), today),
      _FeePeriod.oneYear => (today.subtract(const Duration(days: 365)), today),
      _FeePeriod.all => (null, today),
    };
  }

  Future<void> _loadRealFees() async {
    final token = await _accessToken();
    if (token == null || !mounted) return;
    setState(() {
      _loadingRealFees = true;
      _realFeesError = false;
    });
    try {
      final reader = PortfolioReader(_http, token);
      final (start, end) = _periodRange();
      final filters = <String, String>{
        if (start != null) 'start_date': isoDay(start),
        'end_date': isoDay(end),
      };

      final results = await Future.wait([
        reader.list('trades', filters),
        reader.list('transactions', filters),
      ]);
      if (!mounted) return;

      final rawTrades = results[0];
      final rawTransactions = results[1];

      final tradeEntries = <({
        String accountName,
        String ticker,
        double fee,
        double tradeAmount,
      })>[];
      for (final row in rawTrades) {
        final cur = (row['currency'] ?? row['amount_currency'])?.toString();
        if (cur != null && cur != _currency) continue;
        final fee = double.tryParse('${row['fee_decimal'] ?? row['fee']}') ??
            moneyValue(row['fee']) ??
            0.0;
        final amount = moneyValue(row['amount']) ?? 0.0;
        final accountName = row['account']?['name']?.toString() ?? '—';
        final ticker =
            (row['security']?['ticker'] ?? row['name'] ?? '').toString();
        tradeEntries.add((
          accountName: accountName,
          ticker: ticker,
          fee: fee,
          tradeAmount: amount,
        ));
      }

      final txFeeEntries =
          <({String accountName, String label, double feeAmount})>[];
      for (final row in rawTransactions) {
        if (row['split_parent'] == true) continue;
        if (row['currency']?.toString() != _currency) continue;
        final invLabel =
            (row['investment_activity_label'] ?? '').toString().toLowerCase();
        final catName =
            (row['category']?['name'] ?? '').toString().toLowerCase();
        final isFee = const {'fee', 'commission', 'fees'}.contains(invLabel) ||
            catName == 'fees' ||
            catName == 'frais' ||
            catName.contains('frais banc') ||
            catName.contains('bank fee');
        if (!isFee) continue;
        final cents = row['signed_amount_cents'];
        final amount = cents is int
            ? cents.abs() / minorScale(_currency)
            : (moneyValue(row['amount'])?.abs() ?? 0.0);
        if (amount <= 0) continue;
        txFeeEntries.add((
          accountName: row['account']?['name']?.toString() ?? '—',
          label: invLabel.isNotEmpty ? invLabel : catName,
          feeAmount: amount,
        ));
      }

      final summary = FeeAnalysisEngine.aggregateRealFees(
        currency: _currency,
        trades: tradeEntries,
        feeTransactions: txFeeEntries,
      );
      setState(() {
        _realFees = summary;
        _updatedAt = DateTime.now();
      });
    } catch (_) {
      if (mounted) setState(() => _realFeesError = true);
    } finally {
      if (mounted) setState(() => _loadingRealFees = false);
    }
  }

  OngoingFeesSummary _computeOngoing() {
    final holdingRows = <({String ticker, String name, double value})>[];
    final accountRows =
        <({String accountId, String accountName, double value})>[];

    for (final wallet in _wallets) {
      if (wallet.account.currency != _currency) continue;
      final accountVal = wallet.account.balanceAmount ??
          moneyValue(wallet.account.balance) ??
          0.0;
      accountRows.add((
        accountId: wallet.account.id,
        accountName: wallet.account.name,
        value: accountVal,
      ));
      for (final h in wallet.positions ?? const []) {
        final val = double.tryParse(h.reportingAmount ?? '') ??
            double.tryParse(h.amountDecimal ?? '') ??
            moneyValue(h.amount) ??
            0.0;
        if (val <= 0) continue;
        holdingRows.add((
          ticker: h.displayTicker.isNotEmpty ? h.displayTicker : (h.ticker ?? ''),
          name: h.securityName ?? h.displayTicker,
          value: val,
        ));
      }
    }

    return FeeAnalysisEngine.analyzeOngoing(
      currency: _currency,
      holdings: holdingRows,
      accounts: accountRows,
      config: _config,
    );
  }

  Future<void> _saveConfig(FeeRateConfig next) async {
    setState(() => _config = next);
    await _storage?.save(next);
    if (widget.storage == null) {
      unawaited(() async {
        final token = await _accessToken();
        if (token == null) return;
        await ForSureStateSync.instance.pushPatch(
          accessToken: token,
          feeConfig: next,
        );
      }());
    }
  }

  Future<void> _editRateDialog({
    required String title,
    required double currentRate,
    required ValueChanged<double> onSaved,
    VoidCallback? onReset,
  }) async {
    final l = AppLocalizations.of(context);
    var draft = (currentRate * 100).toStringAsFixed(2);
    double? parse(String raw) {
      final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
      if (parsed == null || !parsed.isFinite) return null;
      return (parsed.clamp(0.0, 15.0) / 100.0).toDouble();
    }

    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: draft,
          autofocus: true,
          onChanged: (v) => draft = v,
          onFieldSubmitted: (v) => Navigator.pop(context, parse(v)),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: '% / yr'),
        ),
        actions: [
          if (onReset != null)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                onReset();
              },
              child: Text(l.feesResetDefault),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, parse(draft)),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    if (result != null && mounted) onSaved(result);
  }

  String _formatMoney(double value, {bool compact = false, int? decimals}) {
    final locale = Localizations.localeOf(context).toString();
    if (compact && value.abs() >= 100000) {
      return NumberFormat.compactSimpleCurrency(
        locale: locale,
        name: _currency,
      ).format(value);
    }
    return NumberFormat.simpleCurrency(
      locale: locale,
      name: _currency,
      decimalDigits: decimals,
    ).format(value);
  }

  String _formatPercent(double ratio, {int decimals = 2}) {
    final locale = Localizations.localeOf(context).toString();
    return NumberFormat.decimalPercentPattern(
      locale: locale,
      decimalDigits: decimals,
    ).format(ratio);
  }

  String _mask(String text, bool hidden) =>
      hidden ? MoneyMasker.mask(text) : text;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final palette = SureColors.of(context).palette;
    final ongoing = _computeOngoing();

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: l.feesTitle,
          updatedAt: _updatedAt,
          isRefreshing: _loadingWallets || _loadingRealFees,
          refreshFailed: _realFeesError,
          onRetry: _loadRealFees,
        ),
        actions: [
          IconButton(
            tooltip: hidden
                ? l.navShowAmounts
                : l.settingsPrivacyHideAmountsLabel,
            icon: Icon(
              hidden
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: () => context.read<PrivacyProvider>().toggle(),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.sm,
            SureSpacing.xl,
            SureSpacing.huge + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            SureSegmentedControl<_FeeTab>(
              selected: _tab,
              onChanged: (t) => setState(() => _tab = t),
              segments: [
                SureSegment(value: _FeeTab.real, label: l.feesTabReal),
                SureSegment(value: _FeeTab.ongoing, label: l.feesTabOngoing),
                SureSegment(value: _FeeTab.drag, label: l.feesTabDrag),
              ],
            ),
            const SizedBox(height: SureSpacing.lg),
            switch (_tab) {
              _FeeTab.real => _buildRealFeesTab(l, hidden, palette),
              _FeeTab.ongoing => _buildOngoingTab(l, hidden, palette, ongoing),
              _FeeTab.drag => _buildFeeDragTab(l, hidden, palette, ongoing),
            },
          ],
        ),
      ),
    );
  }

  Widget _buildRealFeesTab(
    AppLocalizations l,
    bool hidden,
    SureTokenPalette palette,
  ) {
    final theme = Theme.of(context).textTheme;
    final summary = _realFees;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final entry in [
                (_FeePeriod.oneMonth, l.positionPriceMonthShort),
                (_FeePeriod.ytd, l.performanceRangeYtd),
                (_FeePeriod.oneYear, l.performanceYearShort),
                (_FeePeriod.all, l.allTime),
              ]) ...[
                SureChip(
                  label: entry.$2,
                  selected: _period == entry.$1,
                  onSelected: (_) {
                    if (_period == entry.$1) return;
                    setState(() => _period = entry.$1);
                    if (widget.initialRealFees == null) _loadRealFees();
                  },
                ),
                const SizedBox(width: SureSpacing.sm),
              ],
            ],
          ),
        ),
        const SizedBox(height: SureSpacing.lg),
        if (_realFeesError && summary == null)
          SureStatus.loadError(onRetry: _loadRealFees)
        else if (summary == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: SureSpacing.huge),
            child: SureLoading(),
          )
        else ...[
          SureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.feesTotalPaid,
                  style:
                      theme.labelLarge?.copyWith(color: palette.textSecondary),
                ),
                const SizedBox(height: SureSpacing.xs),
                Text(
                  _mask(_formatMoney(summary.totalFees), hidden),
                  style: SureMoney.tabular(
                    theme.headlineLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: SureSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _FeeKpi(
                        label: l.feesTradingFees,
                        value: _mask(_formatMoney(summary.tradingFees), hidden),
                      ),
                    ),
                    const SizedBox(width: SureSpacing.sm),
                    Expanded(
                      child: _FeeKpi(
                        label: l.feesAccountBankFees,
                        value: _mask(_formatMoney(summary.accountFees), hidden),
                      ),
                    ),
                  ],
                ),
                if (summary.feeToVolumeRatio != null) ...[
                  const SizedBox(height: SureSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: _FeeKpi(
                          label: l.feesTradedVolume,
                          value: _mask(
                            _formatMoney(summary.tradedVolume, compact: true),
                            hidden,
                          ),
                        ),
                      ),
                      const SizedBox(width: SureSpacing.sm),
                      Expanded(
                        child: _FeeKpi(
                          label: l.feesVolumeRatio,
                          value: _formatPercent(summary.feeToVolumeRatio!),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (summary.byAccount.isEmpty && summary.bySecurity.isEmpty) ...[
            const SizedBox(height: SureSpacing.lg),
            SureStatus(
              icon: Icons.check_circle_outline,
              title: l.feesNoPaidFees,
            ),
          ],
          if (summary.byAccount.isNotEmpty) ...[
            const SizedBox(height: SureSpacing.lg),
            SureListGroup(
              header: l.feesByAccount,
              children: [
                for (final row in summary.byAccount)
                  SureListRow(
                    title: row.label,
                    subtitle: l.feesEventCount(row.count),
                    trailing: Text(
                      _mask(_formatMoney(row.amount), hidden),
                      style: SureMoney.tabular(theme.titleSmall),
                    ),
                  ),
              ],
            ),
          ],
          if (summary.bySecurity.isNotEmpty) ...[
            const SizedBox(height: SureSpacing.lg),
            SureListGroup(
              header: l.feesBySecurity,
              children: [
                for (final row in summary.bySecurity)
                  SureListRow(
                    title: row.label,
                    subtitle: l.feesEventCount(row.count),
                    trailing: Text(
                      _mask(_formatMoney(row.amount), hidden),
                      style: SureMoney.tabular(theme.titleSmall),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildOngoingTab(
    AppLocalizations l,
    bool hidden,
    SureTokenPalette palette,
    OngoingFeesSummary ongoing,
  ) {
    final theme = Theme.of(context).textTheme;
    final highFeeHoldings =
        ongoing.holdings.where((h) => h.isHighFee).toList();
    final highFeeAccounts =
        ongoing.accounts.where((a) => a.isHighFee).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.feesWeightedRate,
                style: theme.labelLarge?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: SureSpacing.xs),
              Text(
                '${_formatPercent(ongoing.totalWeightedRate)} / ${l.projectionsYearsUnit}',
                style: SureMoney.tabular(
                  theme.headlineLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: SureSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _FeeKpi(
                      label: l.feesEstimatedAnnualCost,
                      value: _mask(
                        _formatMoney(ongoing.totalAnnualCost, decimals: 0),
                        hidden,
                      ),
                    ),
                  ),
                  const SizedBox(width: SureSpacing.sm),
                  Expanded(
                    child: _FeeKpi(
                      label: l.feesTerVsWrapper,
                      value:
                          '${_formatPercent(ongoing.weightedTerRate)} + ${_formatPercent(ongoing.weightedWrapperRate)}',
                    ),
                  ),
                ],
              ),
              if (highFeeHoldings.isNotEmpty || highFeeAccounts.isNotEmpty) ...[
                const SizedBox(height: SureSpacing.md),
                Container(
                  padding: const EdgeInsets.all(SureSpacing.md),
                  decoration: BoxDecoration(
                    color: palette.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(SureTokens.radiusMd),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: palette.warning,
                      ),
                      const SizedBox(width: SureSpacing.sm),
                      Expanded(
                        child: Text(
                          l.feesHighFeeAlert(
                            highFeeHoldings.length + highFeeAccounts.length,
                          ),
                          style: theme.bodySmall
                              ?.copyWith(color: palette.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (ongoing.holdings.isNotEmpty) ...[
          const SizedBox(height: SureSpacing.lg),
          SureListGroup(
            header: l.feesHoldingsTerHeader,
            children: [
              for (final h in ongoing.holdings)
                SureListRow(
                  title: h.ticker,
                  subtitle:
                      '${h.isCustom ? l.feesSourceCustom : (h.isKnownDefault ? l.feesSourceAuto : l.feesSourceUnset)} · ${_mask(_formatMoney(h.annualCost, decimals: 0), hidden)}/${l.projectionsYearsUnit}',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatPercent(h.ter),
                        style: SureMoney.tabular(
                          theme.titleSmall?.copyWith(
                            color: h.isHighFee
                                ? palette.warning
                                : palette.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: palette.textSubdued,
                      ),
                    ],
                  ),
                  onTap: () => _editRateDialog(
                    title: '${h.ticker} · TER',
                    currentRate: h.ter,
                    onReset: h.isCustom
                        ? () {
                            final next = Map<String, double>.from(
                              _config.securityTerOverrides,
                            )..remove(h.ticker);
                            _saveConfig(
                              _config.copyWith(securityTerOverrides: next),
                            );
                          }
                        : null,
                    onSaved: (rate) {
                      final next = Map<String, double>.from(
                        _config.securityTerOverrides,
                      )..[h.ticker] = rate;
                      _saveConfig(
                        _config.copyWith(securityTerOverrides: next),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
        if (ongoing.accounts.isNotEmpty) ...[
          const SizedBox(height: SureSpacing.lg),
          SureListGroup(
            header: l.feesAccountsWrapperHeader,
            children: [
              for (final a in ongoing.accounts)
                SureListRow(
                  title: a.accountName,
                  subtitle:
                      '${_mask(_formatMoney(a.annualCost, decimals: 0), hidden)}/${l.projectionsYearsUnit}',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatPercent(a.wrapperRate),
                        style: SureMoney.tabular(
                          theme.titleSmall?.copyWith(
                            color: a.isHighFee
                                ? palette.warning
                                : palette.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: palette.textSubdued,
                      ),
                    ],
                  ),
                  onTap: () => _editRateDialog(
                    title: a.accountName,
                    currentRate: a.wrapperRate,
                    onSaved: (rate) {
                      final next = Map<String, double>.from(
                        _config.accountWrapperFees,
                      )..[a.accountId] = rate;
                      _saveConfig(
                        _config.copyWith(accountWrapperFees: next),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildFeeDragTab(
    AppLocalizations l,
    bool hidden,
    SureTokenPalette palette,
    OngoingFeesSummary ongoing,
  ) {
    final theme = Theme.of(context).textTheme;
    final startingCapital = ongoing.totalInvestedValue > 0
        ? ongoing.totalInvestedValue
        : 25000.0;
    final currentFee = ongoing.totalWeightedRate > 0
        ? ongoing.totalWeightedRate
        : 0.0065;

    final drag = FeeAnalysisEngine.simulateFeeDrag(
      startingCapital: startingCapital,
      monthlyContribution: _monthlyContribution,
      grossAnnualReturn: _grossReturn,
      currentFeeRate: currentFee,
      targetFeeRate: _targetFeeRate,
      horizonYears: _dragHorizon,
      fireTarget: _fireTarget,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.feesDragHeadline(_dragHorizon),
                style: theme.labelLarge?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                l.feesDragComparison(
                  _formatPercent(currentFee),
                  _formatPercent(_targetFeeRate),
                ),
                style: theme.labelSmall?.copyWith(color: palette.info),
              ),
              const SizedBox(height: SureSpacing.xs),
              Text(
                _mask(
                  _formatMoney(
                    drag.points.last.cumulativeLoss,
                    decimals: 0,
                  ),
                  hidden,
                ),
                style: SureMoney.tabular(
                  theme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: drag.points.last.cumulativeLoss > 0
                        ? palette.destructive
                        : palette.success,
                  ),
                ),
              ),
              const SizedBox(height: SureSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _FeeKpi(
                      label: '10 ${l.projectionsYearsUnit}',
                      value: _mask(
                        _formatMoney(drag.lossAt10Years,
                            compact: true, decimals: 0),
                        hidden,
                      ),
                    ),
                  ),
                  const SizedBox(width: SureSpacing.xs),
                  Expanded(
                    child: _FeeKpi(
                      label: '20 ${l.projectionsYearsUnit}',
                      value: _mask(
                        _formatMoney(drag.lossAt20Years,
                            compact: true, decimals: 0),
                        hidden,
                      ),
                    ),
                  ),
                  const SizedBox(width: SureSpacing.xs),
                  Expanded(
                    child: _FeeKpi(
                      label: '30 ${l.projectionsYearsUnit}',
                      value: _mask(
                        _formatMoney(drag.lossAt30Years,
                            compact: true, decimals: 0),
                        hidden,
                      ),
                    ),
                  ),
                ],
              ),
              if (drag.extraFireMonths != null && drag.extraFireMonths! > 0) ...[
                const SizedBox(height: SureSpacing.md),
                Container(
                  padding: const EdgeInsets.all(SureSpacing.md),
                  decoration: BoxDecoration(
                    color: palette.destructive.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(SureTokens.radiusMd),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 18,
                        color: palette.destructive,
                      ),
                      const SizedBox(width: SureSpacing.sm),
                      Expanded(
                        child: Text(
                          l.feesExtraFireDelay(drag.extraFireMonths!),
                          style: theme.bodySmall
                              ?.copyWith(color: palette.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: SureSpacing.lg),
        SureCard(
          child: FeeDragChart(
            points: drag.points,
            formatMoney: (v) => _formatMoney(v, compact: true, decimals: 0),
            currentLabel: l.feesDragCurrentCurve(_formatPercent(currentFee)),
            targetLabel: l.feesDragTargetCurve(_formatPercent(_targetFeeRate)),
            dragLabel: l.feesDragLostLabel,
            hidden: hidden,
          ),
        ),
        const SizedBox(height: SureSpacing.lg),
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.projectionsParameters, style: theme.titleMedium),
              const SizedBox(height: SureSpacing.md),
              _CompactSlider(
                label: l.feesTargetFeeRate,
                valueText: _formatPercent(_targetFeeRate),
                value: (_targetFeeRate * 100).clamp(0.0, 1.5),
                min: 0.0,
                max: 1.5,
                divisions: 30,
                onChanged: (v) =>
                    setState(() => _targetFeeRate = v / 100.0),
              ),
              _CompactSlider(
                label: l.projectionsMonthlyContribution,
                valueText: _mask(
                  _formatMoney(_monthlyContribution, decimals: 0),
                  hidden,
                ),
                value: _monthlyContribution.clamp(0, 5000),
                min: 0,
                max: 5000,
                divisions: 50,
                onChanged: (v) => setState(
                  () => _monthlyContribution = (v / 100).round() * 100.0,
                ),
              ),
              _CompactSlider(
                label: l.projectionsExpectedReturn,
                valueText: _formatPercent(_grossReturn, decimals: 1),
                value: (_grossReturn * 100).clamp(2.0, 12.0),
                min: 2.0,
                max: 12.0,
                divisions: 20,
                onChanged: (v) => setState(() => _grossReturn = v / 100.0),
              ),
              _CompactSlider(
                label: l.projectionsHorizon,
                valueText: l.projectionsYearsCount(_dragHorizon),
                value: _dragHorizon.toDouble().clamp(10, 40),
                min: 10,
                max: 40,
                divisions: 30,
                onChanged: (v) =>
                    setState(() => _dragHorizon = math.max(10, v.round())),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeeKpi extends StatelessWidget {
  const _FeeKpi({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: palette.surfaceInset,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.labelSmall?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SureMoney.tabular(
              theme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactSlider extends StatelessWidget {
  const _CompactSlider({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label, style: theme.bodyMedium)),
            Text(
              valueText,
              style: SureMoney.tabular(
                theme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
