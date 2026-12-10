import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/account.dart';
import '../models/cash_flow.dart';
import '../models/wealth_projection.dart';
import '../providers/accounts_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/api_config.dart';
import '../services/cash_flow_service.dart';
import '../services/connectivity_service.dart';
import '../services/forsure_state_sync.dart';
import '../widgets/forsure_save_feedback.dart';
import '../services/projection_storage.dart';
import '../services/wealth_projection_engine.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/money_masker.dart';
import '../widgets/money_text.dart';
import '../widgets/projection_charts.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_chip.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_segmented_control.dart';

enum _ProjectionTab { compound, fire, monteCarlo }

enum _CapitalBasis { invested, netWorth }

/// Client-side wealth simulator: compound interest, FIRE milestones, and
/// Monte Carlo probability cones pre-filled from the user's live Sure data.
class ProjectionsScreen extends StatefulWidget {
  const ProjectionsScreen({
    super.key,
    this.cashFlowService,
    this.storage,
    this.initialInputs,
    this.currency,
  });

  final CashFlowService? cashFlowService;
  final ProjectionStorage? storage;
  final ProjectionInputs? initialInputs;
  final String? currency;

  @override
  State<ProjectionsScreen> createState() => _ProjectionsScreenState();
}

class _ProjectionsScreenState extends State<ProjectionsScreen> {
  late final CashFlowService _cashFlowService =
      widget.cashFlowService ?? CashFlowService();

  _ProjectionTab _tab = _ProjectionTab.compound;
  _CapitalBasis _capitalBasis = _CapitalBasis.invested;

  late ProjectionInputs _inputs;
  List<ProjectionInputs> _scenarios = [];
  String _currency = 'EUR';

  double? _liveInvestedWealth;
  double? _liveNetWorth;
  double? _liveMonthlySavings;
  double? _liveMonthlyExpenses;
  bool _prefilledFromLive = false;
  bool _loadingLiveCashFlow = false;

  CompoundProjectionResult? _compoundResult;
  MonteCarloResult? _monteCarloResult;
  ProjectionInputs? _lastMcInputs;

  ProjectionStorage? _storage;
  Timer? _syncDebounce;
  ({ProjectionInputs inputs, int revision})? _pendingProjection;
  late final _preferences =
      widget.storage == null ? context.read<ForSurePreferences?>() : null;
  String? _syncedScenarios;
  bool _sendingProjection = false;

  @override
  void initState() {
    super.initState();
    _inputs = widget.initialInputs ??
        const ProjectionInputs(
          startingCapital: 10000,
          monthlyContribution: 500,
          monthlyExpenses: 2000,
        );
    _preferences?.addListener(_applySyncedScenarios);
    _recompute(includeMonteCarlo: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    _syncDebounce?.cancel();
    unawaited(_sendProjectionDraft());
    _preferences?.removeListener(_applySyncedScenarios);
    if (widget.cashFlowService == null) _cashFlowService.close();
    super.dispose();
  }

  ProjectionStorage? _resolveStorage() {
    if (widget.storage != null) return widget.storage;
    try {
      final auth = context.read<AuthProvider>();
      final userId = auth.user?.id;
      if (userId == null || userId.isEmpty) return null;
      return ProjectionStorage('${ApiConfig.baseUrl}.$userId');
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _initialize() async {
    if (!mounted) return;
    if (_preferences == null) _storage = _resolveStorage();
    _readLiveAccounts();

    final saved = _preferences?.state.projections ??
        await _storage?.loadScenarios() ??
        const <ProjectionInputs>[];
    if (_preferences != null) {
      _syncedScenarios = jsonEncode(_scenarioJson(saved));
    }
    if (!mounted) return;

    if (widget.initialInputs == null) {
      if (saved.isNotEmpty) {
        setState(() {
          _scenarios = saved;
          _inputs = saved.first;
          _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
        });
      } else {
        _applyLiveCapital(updateInputs: true);
      }
    } else {
      setState(() {
        _scenarios = saved;
      });
    }

    await _loadLiveCashFlow(
        applyIfFresh: widget.initialInputs == null && saved.isEmpty);
  }

  static List<Map<String, dynamic>> _scenarioJson(
          List<ProjectionInputs> scenarios) =>
      [for (final scenario in scenarios) scenario.toJson()];

  void _applySyncedScenarios() {
    if (!mounted) return;
    final scenarios = _preferences!.state.projections;
    final signature = jsonEncode(_scenarioJson(scenarios));
    if (_syncedScenarios == signature) return;
    _syncedScenarios = signature;
    setState(() {
      _scenarios = scenarios;
      if (_sendingProjection || _syncDebounce?.isActive == true) return;
      final selected =
          scenarios.where((value) => value.id == _inputs.id).firstOrNull;
      _inputs = selected ?? scenarios.firstOrNull ?? _freshInputs();
      _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
    });
  }

  ProjectionInputs _freshInputs() =>
      widget.initialInputs ??
      ProjectionInputs(
        startingCapital: _liveInvestedWealth ?? _liveNetWorth ?? 10000,
        monthlyContribution: _liveMonthlySavings ?? 500,
        monthlyExpenses: _liveMonthlyExpenses ?? 2000,
      );

  Future<bool> _saveScenarios(List<ProjectionInputs> scenarios,
      {int? expectedRevision}) async {
    final preferences = _preferences;
    if (preferences == null) {
      await _storage?.saveScenarios(scenarios);
      return true;
    }
    _sendingProjection = true;
    final result = await preferences.save(
        ForSureSection.projections, _scenarioJson(scenarios),
        expectedRevision: expectedRevision ??
            preferences.state.revision(ForSureSection.projections));
    _sendingProjection = false;
    if (mounted && result != ForSureSaveResult.saved) {
      if (result == ForSureSaveResult.conflict) {
        _syncedScenarios = null;
        _applySyncedScenarios();
      }
      showForSureSaveFailure(context, result);
    }
    return result == ForSureSaveResult.saved;
  }

  void _readLiveAccounts() {
    AccountsProvider? accountsProvider;
    try {
      accountsProvider = context.read<AccountsProvider>();
    } on ProviderNotFoundException {
      return;
    }

    final currency = widget.currency ??
        accountsProvider.familyCurrency ??
        _dominantCurrency(accountsProvider.accounts) ??
        'EUR';

    final invested = _sumInvestedAccounts(accountsProvider.accounts, currency);
    final netWorth = accountsProvider.netWorthAmount ??
        _sumAllNetWorth(accountsProvider.accounts, currency);

    setState(() {
      _currency = currency;
      _liveInvestedWealth = invested;
      _liveNetWorth = netWorth;
      if ((invested == null || invested <= 0) &&
          netWorth != null &&
          netWorth > 0) {
        _capitalBasis = _CapitalBasis.netWorth;
      }
    });
  }

  static String? _dominantCurrency(List<Account> accounts) {
    final counts = <String, int>{};
    for (final a in accounts) {
      if (a.excludeFromReports) continue;
      counts.update(a.currency, (n) => n + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return null;
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }

  static double? _sumInvestedAccounts(List<Account> accounts, String currency) {
    var sum = 0.0;
    var found = false;
    for (final a in accounts) {
      if (a.excludeFromReports) continue;
      if (a.accountType != 'investment' && a.accountType != 'crypto') continue;
      if (a.currency != currency) continue;
      final amount = a.balanceAmount;
      if (amount != null && amount.isFinite) {
        sum += amount;
        found = true;
      }
    }
    return found ? math.max(0.0, sum) : null;
  }

  static double? _sumAllNetWorth(List<Account> accounts, String currency) {
    var sum = 0.0;
    var found = false;
    for (final a in accounts) {
      if (a.excludeFromReports || a.currency != currency) continue;
      final amount = a.balanceAmount;
      if (amount == null || !amount.isFinite) continue;
      sum += a.isLiability ? -amount.abs() : amount;
      found = true;
    }
    return found ? math.max(0.0, sum) : null;
  }

  void _applyLiveCapital({required bool updateInputs}) {
    final capital = _capitalBasis == _CapitalBasis.invested
        ? (_liveInvestedWealth ?? _liveNetWorth)
        : (_liveNetWorth ?? _liveInvestedWealth);
    if (capital == null || !updateInputs) return;
    setState(() {
      _inputs = _inputs.copyWith(startingCapital: _roundClean(capital));
      _prefilledFromLive = true;
      _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
    });
  }

  Future<void> _loadLiveCashFlow({required bool applyIfFresh}) async {
    AuthProvider? auth;
    ConnectivityService? connectivity;
    try {
      auth = context.read<AuthProvider>();
    } on ProviderNotFoundException {
      return;
    }
    try {
      connectivity = context.read<ConnectivityService>();
    } on ProviderNotFoundException {
      connectivity = null;
    }

    final range = CashFlowPeriod.last365Days.rangeFor(DateTime.now());
    setState(() => _loadingLiveCashFlow = true);
    try {
      Map<String, dynamic>? result =
          await _cashFlowService.cachedReport(range, allowExpired: true);
      final offline = connectivity?.isOffline ?? false;
      if (!offline && result == null) {
        final token = await auth.getValidAccessToken();
        if (token != null && mounted) {
          result = await _cashFlowService.getCashFlow(
            accessToken: token,
            range: range,
          );
        }
      }
      if (!mounted) return;
      final report = result?['report'];
      if (result?['success'] == true && report is CashFlowReport) {
        final days = math.max(
          1,
          report.endDate.difference(report.startDate).inDays + 1,
        );
        final months = math.max(1.0, days / 30.4375);
        final avgExpenses = report.spending > 0 ? report.spending / months : null;
        final avgSavings =
            report.netSavings > 0 ? report.netSavings / months : null;

        setState(() {
          if (report.currency.isNotEmpty && widget.currency == null) {
            _currency = report.currency;
          }
          _liveMonthlyExpenses = avgExpenses;
          _liveMonthlySavings = avgSavings;
          if (applyIfFresh && _scenarios.isEmpty) {
            _inputs = _inputs.copyWith(
              monthlyExpenses: avgExpenses != null
                  ? _roundToStep(avgExpenses, 50)
                  : _inputs.monthlyExpenses,
              monthlyContribution: avgSavings != null
                  ? _roundToStep(avgSavings, 25)
                  : _inputs.monthlyContribution,
            );
            _prefilledFromLive = true;
            _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
          }
        });
      }
    } catch (_) {
      // Cash flow pre-fill is opportunistic; simulator stays usable offline.
    } finally {
      if (mounted) setState(() => _loadingLiveCashFlow = false);
    }
  }

  static double _roundClean(double value) => value.roundToDouble();

  static double _roundToStep(double value, double step) {
    if (value <= 0) return 0;
    return ((value / step).round() * step).toDouble();
  }

  void _updateInputs(ProjectionInputs next, {bool persistActive = true}) {
    setState(() {
      _inputs = next;
      _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
    });
    if (persistActive) {
      unawaited(_persistActiveScenario(next));
    }
  }

  List<ProjectionInputs> _withScenario(ProjectionInputs active) {
    final list = List<ProjectionInputs>.from(_scenarios);
    final index = list.indexWhere((s) => s.id == active.id);
    if (list.isEmpty) {
      list.add(active);
    } else {
      list[index < 0 ? 0 : index] = active;
    }
    return list;
  }

  Future<void> _persistActiveScenario(ProjectionInputs active) async {
    final preferences = _preferences;
    if (preferences == null) {
      if (_storage == null) return;
      _scenarios = _withScenario(active);
      await _storage!.saveScenarios(_scenarios);
      return;
    }
    _pendingProjection = (
      inputs: active,
      revision: preferences.state.revision(ForSureSection.projections)
    );
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 450),
        () => unawaited(_sendProjectionDraft()));
  }

  Future<void> _sendProjectionDraft() async {
    final draft = _pendingProjection;
    if (_sendingProjection || draft == null) return;
    _pendingProjection = null;
    final saved = await _saveScenarios(_withScenario(draft.inputs),
        expectedRevision: draft.revision);
    final next = _pendingProjection;
    if (next == null) return;
    final revision = _preferences!.state.revision(ForSureSection.projections);
    if (saved &&
        next.revision == draft.revision &&
        revision == draft.revision + 1) {
      // A newer drag in this screen can build on its own acknowledged write.
      _pendingProjection = (inputs: next.inputs, revision: revision);
    }
    if (_syncDebounce?.isActive != true) unawaited(_sendProjectionDraft());
  }

  final _contributionStarts = <String, DateTime>{};

  int get _contributionDelay {
    final first = _contributionStarts[_inputs.id];
    return first == null
        ? 0
        : WealthProjectionEngine.monthsUntilContribution(DateTime.now(), first);
  }

  Future<void> _pickContributionStart() async {
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month);
    final id = _inputs.id;
    final existing = _contributionStarts[id];
    final selected = await showDatePicker(
      context: context,
      initialDate: existing != null && existing.isAfter(thisMonth)
          ? existing
          : thisMonth,
      firstDate: thisMonth,
      lastDate: DateTime(now.year + 50, now.month),
    );
    if (!mounted || selected == null || _inputs.id != id) return;
    _setContributionStart(DateTime(selected.year, selected.month));
  }

  void _setContributionStart(DateTime? start) {
    setState(() {
      if (start == null) {
        _contributionStarts.remove(_inputs.id);
      } else {
        _contributionStarts[_inputs.id] = start;
      }
      _monteCarloResult = null;
      _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
    });
  }

  void _recompute({required bool includeMonteCarlo}) {
    _compoundResult = WealthProjectionEngine.project(_inputs,
        contributionDelayMonths: _contributionDelay);
    if (includeMonteCarlo) {
      _monteCarloResult = WealthProjectionEngine.runMonteCarlo(_inputs,
          contributionDelayMonths: _contributionDelay);
      _lastMcInputs = _inputs;
    } else if (_lastMcInputs != _inputs) {
      _monteCarloResult = null;
    }
  }

  void _selectTab(_ProjectionTab tab) {
    setState(() {
      _tab = tab;
      if (tab == _ProjectionTab.monteCarlo &&
          (_monteCarloResult == null || _lastMcInputs != _inputs)) {
        _monteCarloResult = WealthProjectionEngine.runMonteCarlo(_inputs,
          contributionDelayMonths: _contributionDelay);
        _lastMcInputs = _inputs;
      }
    });
  }

  void _resetToLiveData() {
    final l = AppLocalizations.of(context);
    final capital = _capitalBasis == _CapitalBasis.invested
        ? (_liveInvestedWealth ?? _liveNetWorth)
        : (_liveNetWorth ?? _liveInvestedWealth);
    final next = _inputs.copyWith(
      startingCapital:
          capital != null ? _roundClean(capital) : _inputs.startingCapital,
      monthlyContribution: _liveMonthlySavings != null
          ? _roundToStep(_liveMonthlySavings!, 25)
          : _inputs.monthlyContribution,
      monthlyExpenses: _liveMonthlyExpenses != null
          ? _roundToStep(_liveMonthlyExpenses!, 50)
          : _inputs.monthlyExpenses,
    );
    _prefilledFromLive = true;
    _updateInputs(next);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.projectionsResetApplied)),
    );
  }

  Future<void> _saveScenarioAs() async {
    final l = AppLocalizations.of(context);
    var draftName = '';
    final revision = _preferences?.state.revision(ForSureSection.projections);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.projectionsSaveScenarioTitle),
        content: TextFormField(
          autofocus: true,
          onChanged: (value) => draftName = value,
          onFieldSubmitted: (value) => Navigator.pop(context, value.trim()),
          decoration: InputDecoration(
            labelText: l.projectionsScenarioNameLabel,
            hintText: l.projectionsScenarioNameHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draftName.trim()),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final id = 'sc_${DateTime.now().millisecondsSinceEpoch}';
    final created = _inputs.copyWith(id: id, name: name);
    final updated = [
      if (_scenarios.isEmpty)
        _inputs.copyWith(id: ProjectionInputs.defaultScenarioId, name: '')
      else
        ..._scenarios,
      created,
    ];
    _syncDebounce?.cancel();
    _pendingProjection = null;
    if (!await _saveScenarios(updated, expectedRevision: revision) || !mounted) {
      return;
    }
    setState(() {
      _scenarios = _preferences?.state.projections ?? updated;
      _inputs =
          _scenarios.where((value) => value.id == created.id).firstOrNull ??
              created;
      _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
    });
  }

  Future<void> _deleteScenario(ProjectionInputs scenario) async {
    if (scenario.id == ProjectionInputs.defaultScenarioId) return;
    final updated = _scenarios.where((s) => s.id != scenario.id).toList();
    _syncDebounce?.cancel();
    _pendingProjection = null;
    if (!await _saveScenarios(updated) || !mounted) return;
    setState(() {
      _scenarios = _preferences?.state.projections ?? updated;
      if (_inputs.id == scenario.id) {
        _inputs = updated.isNotEmpty
            ? updated.first
            : _inputs.copyWith(id: ProjectionInputs.defaultScenarioId, name: '');
        _recompute(includeMonteCarlo: _tab == _ProjectionTab.monteCarlo);
      }
    });
  }

  Future<void> _editNumberDialog({
    required String title,
    required double currentValue,
    required String suffix,
    required double min,
    required double max,
    int decimals = 0,
    required ValueChanged<double> onSaved,
  }) async {
    final l = AppLocalizations.of(context);
    var draftText = currentValue.toStringAsFixed(decimals);
    double? parseDraft(String raw) {
      final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
      if (parsed == null || !parsed.isFinite) return null;
      return parsed.clamp(min, max).toDouble();
    }

    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: draftText,
          autofocus: true,
          onChanged: (value) => draftText = value,
          onFieldSubmitted: (value) => Navigator.pop(context, parseDraft(value)),
          keyboardType:
              TextInputType.numberWithOptions(decimal: decimals > 0),
          decoration: InputDecoration(suffixText: suffix),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, parseDraft(draftText)),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    if (result != null && mounted) onSaved(result);
  }

  String _formatMoney(double value, {bool compact = false}) {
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
      decimalDigits: 0,
    ).format(value);
  }

  String _formatPercent(double ratio, {int decimals = 1}) {
    final locale = Localizations.localeOf(context).toString();
    return NumberFormat.decimalPercentPattern(
      locale: locale,
      decimalDigits: decimals,
    ).format(ratio);
  }

  String _maybeMask(String text, bool hidden) =>
      hidden ? MoneyMasker.mask(text) : text;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final palette = SureColors.of(context).palette;
    final hasLiveData = _liveInvestedWealth != null ||
        _liveNetWorth != null ||
        _liveMonthlySavings != null ||
        _liveMonthlyExpenses != null;

    final hasBothBases = _liveInvestedWealth != null &&
        _liveNetWorth != null &&
        (_liveInvestedWealth! - _liveNetWorth!).abs() > 1;

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: l.projectionsTitle,
          isRefreshing: _loadingLiveCashFlow,
          refreshingLabel: l.projectionsLoadingLiveData,
          contextLabel: _prefilledFromLive ? l.projectionsPrefilledHint : null,
        ),
        actions: [
          if (hasLiveData)
            IconButton(
              tooltip: l.projectionsResetToLive,
              icon: const Icon(Icons.refresh),
              onPressed: _resetToLiveData,
            ),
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
            SureSegmentedControl<_ProjectionTab>(
              selected: _tab,
              onChanged: _selectTab,
              segments: [
                SureSegment(
                  value: _ProjectionTab.compound,
                  label: l.projectionsTabCompound,
                ),
                SureSegment(
                  value: _ProjectionTab.fire,
                  label: l.projectionsTabFire,
                ),
                SureSegment(
                  value: _ProjectionTab.monteCarlo,
                  label: l.projectionsTabMonteCarlo,
                ),
              ],
            ),
            const SizedBox(height: SureSpacing.md),
            _buildScenarioBar(l, palette),
            if (hasBothBases) ...[
              const SizedBox(height: SureSpacing.sm),
              _buildCapitalBasisSelector(l),
            ],
            const SizedBox(height: SureSpacing.lg),
            switch (_tab) {
              _ProjectionTab.compound => _buildCompoundTab(l, hidden, palette),
              _ProjectionTab.fire => _buildFireTab(l, hidden, palette),
              _ProjectionTab.monteCarlo =>
                _buildMonteCarloTab(l, hidden, palette),
            },
          ],
        ),
      ),
    );
  }

  Widget _buildScenarioBar(AppLocalizations l, SureTokenPalette palette) {
    final scenarios = _scenarios.isEmpty
        ? [_inputs.copyWith(id: ProjectionInputs.defaultScenarioId, name: '')]
        : _scenarios;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final scenario in scenarios) ...[
            SureChip(
              label: scenario.name.isEmpty
                  ? l.projectionsScenarioBase
                  : scenario.name,
              selected: scenario.id == _inputs.id,
              onSelected: (_) =>
                  _updateInputs(scenario, persistActive: false),
            ),
            if (scenario.id != ProjectionInputs.defaultScenarioId &&
                scenario.id == _inputs.id)
              IconButton(
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                tooltip: l.commonDelete,
                icon: Icon(Icons.close, color: palette.textSecondary),
                onPressed: () => _deleteScenario(scenario),
              ),
            const SizedBox(width: SureSpacing.sm),
          ],
          ActionChip(
            avatar: Icon(Icons.add, size: 16, color: palette.textSecondary),
            label: Text(l.projectionsSaveScenario),
            onPressed: _saveScenarioAs,
          ),
        ],
      ),
    );
  }

  Widget _buildCapitalBasisSelector(AppLocalizations l) {
    return Wrap(
      spacing: SureSpacing.sm,
      children: [
        SureChip(
          label: l.projectionsBasisInvested,
          selected: _capitalBasis == _CapitalBasis.invested,
          onSelected: (_) {
            setState(() => _capitalBasis = _CapitalBasis.invested);
            _updateInputs(
              _inputs.copyWith(
                startingCapital: _roundClean(_liveInvestedWealth!),
              ),
            );
          },
        ),
        SureChip(
          label: l.projectionsBasisNetWorth,
          selected: _capitalBasis == _CapitalBasis.netWorth,
          onSelected: (_) {
            setState(() => _capitalBasis = _CapitalBasis.netWorth);
            _updateInputs(
              _inputs.copyWith(
                startingCapital: _roundClean(_liveNetWorth!),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCompoundTab(
    AppLocalizations l,
    bool hidden,
    SureTokenPalette palette,
  ) {
    final result = _compoundResult!;
    final theme = Theme.of(context).textTheme;
    final horizonYear = result.points.last.calendarYear;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.projectionsProjectedIn(horizonYear),
                style: theme.labelLarge
                    ?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                _inputs.adjustForInflation
                    ? l.projectionsRealDollarsTag
                    : l.projectionsNominalTag,
                style: theme.labelSmall?.copyWith(color: palette.info),
              ),
              const SizedBox(height: SureSpacing.xs),
              Text(
                _maybeMask(_formatMoney(result.finalValue), hidden),
                style: SureMoney.tabular(
                  theme.headlineLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (_inputs.taxRateOnGains > 0) ...[
                const SizedBox(height: 2),
                Text(
                  '${l.projectionsAfterTax}: ${_maybeMask(_formatMoney(result.finalAfterTaxValue), hidden)}',
                  style: theme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
              ],
              const SizedBox(height: SureSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsTotalContributed,
                      value: _maybeMask(
                        _formatMoney(result.totalContributions, compact: true),
                        hidden,
                      ),
                    ),
                  ),
                  const SizedBox(width: SureSpacing.sm),
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsCompoundGains,
                      value: _maybeMask(
                        _formatMoney(result.totalGains, compact: true),
                        hidden,
                      ),
                      accentColor: result.totalGains >= 0
                          ? palette.success
                          : palette.destructive,
                      sublabel: _formatPercent(result.gainsShare, decimals: 0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: SureSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsMonthlyIncomeAtHorizon,
                      value: _maybeMask(
                        _formatMoney(result.monthlyPassiveIncomeAtHorizon),
                        hidden,
                      ),
                    ),
                  ),
                  const SizedBox(width: SureSpacing.sm),
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsEffectiveRate,
                      value: _formatPercent(result.effectiveAnnualRate),
                    ),
                  ),
                ],
              ),
              if (result.inflectionYearOffset != null) ...[
                const SizedBox(height: SureSpacing.md),
                Container(
                  padding: const EdgeInsets.all(SureSpacing.md),
                  decoration: BoxDecoration(
                    color: palette.success.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(SureTokens.radiusMd),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.bolt, size: 18, color: palette.success),
                      const SizedBox(width: SureSpacing.sm),
                      Expanded(
                        child: Text(
                          l.projectionsInflectionCallout(
                            result.points.first.calendarYear +
                                result.inflectionYearOffset!,
                            result.inflectionYearOffset!,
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
        const SizedBox(height: SureSpacing.lg),
        SureCard(
          child: CompoundGrowthChart(
            points: result.points,
            formatMoney: (v) => _formatMoney(v, compact: true),
            principalLabel: l.projectionsPrincipal,
            contributionsLabel: l.projectionsContributions,
            gainsLabel: l.projectionsGains,
            totalLabel: l.chartTotal,
            fireTarget: result.fireTarget > 0
                ? (_inputs.adjustForInflation
                    ? result.fireTarget
                    : result.fireTarget *
                        math.pow(1 + _inputs.annualInflation, _inputs.horizonYears))
                : null,
            fireLabel: l.projectionsTabFire,
            inflectionYearOffset: result.inflectionYearOffset,
            hidden: hidden,
          ),
        ),
        const SizedBox(height: SureSpacing.lg),
        _buildCompoundParametersCard(l, hidden, palette),
      ],
    );
  }

  Widget _buildCompoundParametersCard(
    AppLocalizations l,
    bool hidden,
    SureTokenPalette palette,
  ) {
    final capitalMax = math.max(500000.0, _inputs.startingCapital * 2.5);
    final monthlyMax = math.max(10000.0, _inputs.monthlyContribution * 2.5);

    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.projectionsParameters,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: SureSpacing.md),
          _ParameterSlider(
            label: l.projectionsStartingCapital,
            valueText: _maybeMask(_formatMoney(_inputs.startingCapital), hidden),
            value: _inputs.startingCapital.clamp(0, capitalMax),
            min: 0,
            max: capitalMax,
            divisions: 100,
            onChanged: (v) => _updateInputs(
              _inputs.copyWith(startingCapital: _roundToStep(v, 500)),
            ),
            onTapValue: () => _editNumberDialog(
              title: l.projectionsStartingCapital,
              currentValue: _inputs.startingCapital,
              suffix: _currency,
              min: 0,
              max: 100000000,
              onSaved: (v) =>
                  _updateInputs(_inputs.copyWith(startingCapital: v)),
            ),
          ),
          _ParameterSlider(
            label: l.projectionsMonthlyContribution,
            valueText:
                _maybeMask(_formatMoney(_inputs.monthlyContribution), hidden),
            value: _inputs.monthlyContribution.clamp(0, monthlyMax),
            min: 0,
            max: monthlyMax,
            divisions: 100,
            onChanged: (v) => _updateInputs(
              _inputs.copyWith(monthlyContribution: _roundToStep(v, 50)),
            ),
            onTapValue: () => _editNumberDialog(
              title: l.projectionsMonthlyContribution,
              currentValue: _inputs.monthlyContribution,
              suffix: _currency,
              min: 0,
              max: 1000000,
              onSaved: (v) =>
                  _updateInputs(_inputs.copyWith(monthlyContribution: v)),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text(l.projectionsContributionStart),
            subtitle: Text(_contributionStarts[_inputs.id] == null
                ? l.projectionsContributionStartNow
                : DateFormat.yMMMM(Localizations.localeOf(context).toString())
                    .format(_contributionStarts[_inputs.id]!)),
            onTap: _pickContributionStart,
            trailing: _contributionStarts[_inputs.id] == null
                ? null
                : IconButton(
                    tooltip: l.projectionsContributionStartNow,
                    icon: const Icon(Icons.clear),
                    onPressed: () => _setContributionStart(null),
                  ),
          ),
          _ParameterSlider(
            label: l.projectionsExpectedReturn,
            valueText: _formatPercent(_inputs.expectedAnnualReturn),
            value: (_inputs.expectedAnnualReturn * 100).clamp(-5.0, 15.0),
            min: -5.0,
            max: 15.0,
            divisions: 40,
            onChanged: (v) => _updateInputs(
              _inputs.copyWith(expectedAnnualReturn: v / 100.0),
            ),
            onTapValue: () => _editNumberDialog(
              title: l.projectionsExpectedReturn,
              currentValue: _inputs.expectedAnnualReturn * 100,
              suffix: '%',
              min: -20,
              max: 30,
              decimals: 1,
              onSaved: (v) => _updateInputs(
                _inputs.copyWith(expectedAnnualReturn: v / 100.0),
              ),
            ),
          ),
          _ParameterSlider(
            label: l.projectionsHorizon,
            valueText: l.projectionsYearsCount(_inputs.horizonYears),
            value: _inputs.horizonYears.toDouble().clamp(5, 45),
            min: 5,
            max: 45,
            divisions: 40,
            onChanged: (v) => _updateInputs(
              _inputs.copyWith(horizonYears: v.round()),
            ),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(l.projectionsAdjustInflation),
            subtitle: Text(
              l.projectionsAdjustInflationSubtitle,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: palette.textSecondary),
            ),
            value: _inputs.adjustForInflation,
            onChanged: (v) =>
                _updateInputs(_inputs.copyWith(adjustForInflation: v)),
          ),
          if (_inputs.adjustForInflation)
            _ParameterSlider(
              label: l.projectionsInflationRate,
              valueText: _formatPercent(_inputs.annualInflation),
              value: (_inputs.annualInflation * 100).clamp(0.0, 8.0),
              min: 0.0,
              max: 8.0,
              divisions: 32,
              onChanged: (v) => _updateInputs(
                _inputs.copyWith(annualInflation: v / 100.0),
              ),
            ),
          const Divider(height: 20),
          _ParameterSlider(
            label: l.projectionsTaxOnGains,
            valueText: _formatPercent(_inputs.taxRateOnGains),
            value: (_inputs.taxRateOnGains * 100).clamp(0.0, 40.0),
            min: 0.0,
            max: 40.0,
            divisions: 40,
            onChanged: (v) => _updateInputs(
              _inputs.copyWith(taxRateOnGains: v / 100.0),
            ),
          ),
          Wrap(
            spacing: SureSpacing.sm,
            children: [
              for (final (label, rate) in const [
                ('0%', 0.0),
                ('17.2%', 0.172),
                ('30%', 0.30),
              ])
                SureChip(
                  label: label,
                  selected: (_inputs.taxRateOnGains - rate).abs() < 0.002,
                  onSelected: (_) => _updateInputs(
                    _inputs.copyWith(taxRateOnGains: rate),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFireTab(
    AppLocalizations l,
    bool hidden,
    SureTokenPalette palette,
  ) {
    final result = _compoundResult!;
    final theme = Theme.of(context).textTheme;
    final clampedProgress = result.fireProgress.clamp(0.0, 1.0);
    final expensesMax = math.max(10000.0, _inputs.monthlyExpenses * 2.5);

    String etaText(double? years, int? year) {
      if (years == null || year == null) return l.projectionsBeyondHorizon;
      if (years <= 0) return l.projectionsMilestoneReached;
      final yrsFormatted = years.toStringAsFixed(1);
      final ageSuffix = _inputs.currentAge != null
          ? ' · ${l.projectionsAgeYears(_inputs.currentAge! + years.ceil())}'
          : '';
      return '${l.projectionsInYears(yrsFormatted)} ($year$ageSuffix)';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.projectionsFireNumber,
                style:
                    theme.labelLarge?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: SureSpacing.xs),
              Text(
                result.fireTarget > 0
                    ? _maybeMask(_formatMoney(result.fireTarget), hidden)
                    : '—',
                style: SureMoney.tabular(
                  theme.headlineLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: SureSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: clampedProgress,
                  minHeight: 8,
                  backgroundColor: palette.surfaceInset,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    result.fireProgress >= 1.0 ? palette.success : palette.info,
                  ),
                ),
              ),
              const SizedBox(height: SureSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l.projectionsFireProgress(
                      _formatPercent(result.fireProgress, decimals: 1),
                    ),
                    style: theme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                  Text(
                    etaText(result.yearsToFire, result.fireCalendarYear),
                    style: theme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: result.fireProgress >= 1.0
                          ? palette.success
                          : palette.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: SureSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsCurrentPassiveIncome,
                      value: _maybeMask(
                        _formatMoney(result.currentMonthlyPassiveIncome),
                        hidden,
                      ),
                    ),
                  ),
                  const SizedBox(width: SureSpacing.sm),
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsMonthlyExpenses,
                      value: _maybeMask(
                        _formatMoney(_inputs.monthlyExpenses),
                        hidden,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: SureSpacing.lg),
        SureListGroup(
          header: l.projectionsFireMilestones,
          children: [
            for (final m in result.milestones)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SureSpacing.lg,
                  vertical: SureSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _milestoneTitle(l, m.kind),
                                style: theme.titleSmall,
                              ),
                              Text(
                                _milestoneSubtitle(l, m.kind),
                                style: theme.bodySmall?.copyWith(
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              m.targetAmount > 0
                                  ? _maybeMask(
                                      _formatMoney(m.targetAmount,
                                          compact: true),
                                      hidden,
                                    )
                                  : '—',
                              style: SureMoney.tabular(theme.titleSmall),
                            ),
                            Text(
                              etaText(m.yearsToReach, m.calendarYear),
                              style: theme.labelSmall?.copyWith(
                                color: m.isReached
                                    ? palette.success
                                    : palette.textSecondary,
                                fontWeight: m.isReached
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: SureSpacing.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: m.progress.clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: palette.surfaceInset,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          m.isReached ? palette.success : palette.info,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: SureSpacing.lg),
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.projectionsFireAssumptions, style: theme.titleMedium),
              const SizedBox(height: SureSpacing.md),
              _ParameterSlider(
                label: l.projectionsMonthlyExpenses,
                valueText:
                    _maybeMask(_formatMoney(_inputs.monthlyExpenses), hidden),
                value: _inputs.monthlyExpenses.clamp(0, expensesMax),
                min: 0,
                max: expensesMax,
                divisions: 100,
                onChanged: (v) => _updateInputs(
                  _inputs.copyWith(monthlyExpenses: _roundToStep(v, 50)),
                ),
                onTapValue: () => _editNumberDialog(
                  title: l.projectionsMonthlyExpenses,
                  currentValue: _inputs.monthlyExpenses,
                  suffix: _currency,
                  min: 0,
                  max: 1000000,
                  onSaved: (v) =>
                      _updateInputs(_inputs.copyWith(monthlyExpenses: v)),
                ),
              ),
              _ParameterSlider(
                label: l.projectionsSafeWithdrawalRate,
                valueText: _formatPercent(_inputs.safeWithdrawalRate),
                value: (_inputs.safeWithdrawalRate * 100).clamp(2.5, 6.0),
                min: 2.5,
                max: 6.0,
                divisions: 14,
                onChanged: (v) => _updateInputs(
                  _inputs.copyWith(safeWithdrawalRate: v / 100.0),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l.projectionsCurrentAge, style: theme.bodyMedium),
                  TextButton(
                    onPressed: () => _editNumberDialog(
                      title: l.projectionsCurrentAge,
                      currentValue: (_inputs.currentAge ?? 30).toDouble(),
                      suffix: l.projectionsYearsUnit,
                      min: 15,
                      max: 95,
                      onSaved: (v) => _updateInputs(
                        _inputs.copyWith(currentAge: v.round()),
                      ),
                    ),
                    child: Text(
                      _inputs.currentAge != null
                          ? l.projectionsAgeYears(_inputs.currentAge!)
                          : l.projectionsSetAge,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonteCarloTab(
    AppLocalizations l,
    bool hidden,
    SureTokenPalette palette,
  ) {
    final mc = _monteCarloResult ??
        WealthProjectionEngine.runMonteCarlo(_inputs,
          contributionDelayMonths: _contributionDelay);
    final compound = _compoundResult!;
    final theme = Theme.of(context).textTheme;
    final prob = mc.fireSuccessProbability;
    final probColor = prob == null
        ? palette.textSecondary
        : prob >= 0.75
            ? palette.success
            : prob >= 0.45
                ? palette.warning
                : palette.destructive;

    final chartFireTarget = compound.fireTarget > 0
        ? (_inputs.adjustForInflation
            ? compound.fireTarget
            : compound.fireTarget *
                math.pow(1 + _inputs.annualInflation, _inputs.horizonYears))
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      l.projectionsFireProbability,
                      style: theme.labelLarge
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  ),
                  Text(
                    l.projectionsSimulationsBadge(mc.simulations),
                    style: theme.labelSmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: SureSpacing.xs),
              Text(
                prob != null ? _formatPercent(prob, decimals: 0) : '—',
                style: SureMoney.tabular(
                  theme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: probColor,
                  ),
                ),
              ),
              const SizedBox(height: SureSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsPessimistic,
                      value: _maybeMask(
                        _formatMoney(mc.p10Final, compact: true),
                        hidden,
                      ),
                      accentColor: palette.destructive,
                    ),
                  ),
                  const SizedBox(width: SureSpacing.xs),
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsMedian,
                      value: _maybeMask(
                        _formatMoney(mc.p50Final, compact: true),
                        hidden,
                      ),
                      accentColor: palette.info,
                    ),
                  ),
                  const SizedBox(width: SureSpacing.xs),
                  Expanded(
                    child: _KpiTile(
                      label: l.projectionsOptimistic,
                      value: _maybeMask(
                        _formatMoney(mc.p90Final, compact: true),
                        hidden,
                      ),
                      accentColor: palette.success,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: SureSpacing.lg),
        SureCard(
          child: MonteCarloConeChart(
            result: mc,
            formatMoney: (v) => _formatMoney(v, compact: true),
            pessimisticLabel: 'P10',
            medianLabel: 'P50',
            optimisticLabel: 'P90',
            fireTarget: chartFireTarget,
            fireLabel: l.projectionsTabFire,
            hidden: hidden,
          ),
        ),
        const SizedBox(height: SureSpacing.lg),
        SureCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.projectionsRiskProfile, style: theme.titleMedium),
              const SizedBox(height: SureSpacing.md),
              _ParameterSlider(
                label: l.projectionsVolatility,
                valueText: _formatPercent(_inputs.annualVolatility),
                value: (_inputs.annualVolatility * 100).clamp(4.0, 40.0),
                min: 4.0,
                max: 40.0,
                divisions: 36,
                onChanged: (v) => _updateInputs(
                  _inputs.copyWith(annualVolatility: v / 100.0),
                ),
              ),
              Wrap(
                spacing: SureSpacing.sm,
                runSpacing: SureSpacing.xs,
                children: [
                  for (final (label, vol) in [
                    (l.projectionsProfileConservative, 0.08),
                    (l.projectionsProfileBalanced, 0.12),
                    (l.projectionsProfileEquities, 0.16),
                    (l.projectionsProfileGrowthCrypto, 0.25),
                  ])
                    SureChip(
                      label: label,
                      selected: (_inputs.annualVolatility - vol).abs() < 0.005,
                      onSelected: (_) => _updateInputs(
                        _inputs.copyWith(annualVolatility: vol),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: SureSpacing.md),
              Text(
                l.projectionsMonteCarloNote(mc.simulations),
                style: theme.bodySmall?.copyWith(color: palette.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _milestoneTitle(AppLocalizations l, FireMilestoneKind kind) =>
      switch (kind) {
        FireMilestoneKind.leanFire => l.projectionsLeanFire,
        FireMilestoneKind.coastFire => l.projectionsCoastFire,
        FireMilestoneKind.fire => l.projectionsFullFire,
        FireMilestoneKind.fatFire => l.projectionsFatFire,
      };

  String _milestoneSubtitle(AppLocalizations l, FireMilestoneKind kind) =>
      switch (kind) {
        FireMilestoneKind.leanFire => l.projectionsLeanFireSubtitle,
        FireMilestoneKind.coastFire =>
          l.projectionsCoastFireSubtitle(_inputs.horizonYears),
        FireMilestoneKind.fire => l.projectionsFullFireSubtitle,
        FireMilestoneKind.fatFire => l.projectionsFatFireSubtitle,
      };
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    this.sublabel,
    this.accentColor,
  });

  final String label;
  final String value;
  final String? sublabel;
  final Color? accentColor;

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
          Row(
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SureMoney.tabular(
                    theme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
              if (sublabel != null) ...[
                const SizedBox(width: 4),
                Text(
                  sublabel!,
                  style: theme.labelSmall?.copyWith(
                    color: accentColor ?? palette.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ParameterSlider extends StatelessWidget {
  const _ParameterSlider({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.onTapValue,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final VoidCallback? onTapValue;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label, style: theme.bodyMedium)),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onTapValue,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      valueText,
                      style: SureMoney.tabular(
                        theme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: onTapValue != null
                              ? palette.info
                              : palette.textPrimary,
                        ),
                      ),
                    ),
                    if (onTapValue != null) ...[
                      const SizedBox(width: 3),
                      Icon(Icons.edit_outlined, size: 13, color: palette.info),
                    ],
                  ],
                ),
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
