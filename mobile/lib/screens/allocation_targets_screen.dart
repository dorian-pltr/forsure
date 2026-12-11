import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../models/scenario_set.dart';
import '../services/forsure_state_sync.dart';
import '../services/scenario_editor.dart';
import '../widgets/scenario_controls.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../widgets/cash_flow_donut_chart.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_card.dart';

class AllocationTargetsScreen extends StatefulWidget {
  const AllocationTargetsScreen({
    super.key,
    required this.securities,
    required this.initialTargets,
    this.currentValues,
    this.preferences,
    this.localKey,
    this.onActiveChanged,
  });

  final Map<String, String> securities;
  final Map<String, double> initialTargets;
  final Map<String, double>? currentValues;
  final ForSurePreferences? preferences;
  final String? localKey;
  final ValueChanged<Map<String, double>>? onActiveChanged;

  @override
  State<AllocationTargetsScreen> createState() =>
      _AllocationTargetsScreenState();
}

class _AllocationTargetsScreenState extends State<AllocationTargetsScreen> {
  static const _unitsPerPercent = 10000;
  static const _fullWeight = 100 * _unitsPerPercent;
  static const _maxTargets = 100;
  static final _tickerPattern = RegExp(r'^[A-Z0-9._-]{1,32}$');
  static final _percentPattern = RegExp(r'^\d{1,3}([.,]\d{1,4})?$');
  static const _colors = [
    Color(0xff396bd4),
    Color(0xff078b79),
    Color(0xff9958bf),
    Color(0xffbd720c),
    Color(0xffcb5276),
    Color(0xff548631),
    Color(0xff607490),
  ];

  late final _editor = ScenarioEditor<Map<String, double>>(
    initial: () => {},
    persist: (set, revision) async {
      final preferences = widget.preferences;
      if (preferences != null) {
        return preferences.save(
            ForSureSection.allocationScenarios, set.toJson(encodeAllocation),
            expectedRevision: revision);
      }
      final key = widget.localKey;
      final prefs = await SharedPreferences.getInstance();
      if (key == null ||
          !await prefs.setString(
              '$key.scenarios', jsonEncode(set.toJson(encodeAllocation)))) {
        return ForSureSaveResult.unavailable;
      }
      widget.onActiveChanged?.call(set.active?.inputs ?? {});
      return ForSureSaveResult.saved;
    },
  );

  Map<String, int> get _weights {
    final values = _editor.inputs;
    return {
      for (final ticker
          in {...widget.securities.keys, ...values.keys}.toList()..sort())
        ticker: ((values[ticker] ?? 0) * _unitsPerPercent).round(),
    };
  }

  void _editWeights(Map<String, int> values) => _editor.edit({
        for (final entry in values.entries)
          if (entry.value > 0 || !widget.securities.containsKey(entry.key))
            entry.key: entry.value / _unitsPerPercent,
      });

  @override
  void initState() {
    super.initState();
    _editor.addListener(_redraw);
    final preferences = widget.preferences;
    if (preferences != null) {
      preferences.addListener(_receive);
      _receive();
    } else {
      _loadLocal();
    }
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  void _receive() {
    final state = widget.preferences!.state;
    _editor.receive(
        state.allocation, state.revision(ForSureSection.allocationScenarios));
  }

  Future<void> _loadLocal() async {
    ScenarioSet<Map<String, double>> set =
        allocationScenarios(widget.initialTargets);
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('${widget.localKey}.scenarios');
      if (raw != null) set = allocationScenarios(jsonDecode(raw));
    } catch (_) {
      // The legacy weights remain available for this account.
    }
    if (mounted) _editor.receive(set, 0);
  }

  @override
  void dispose() {
    widget.preferences?.removeListener(_receive);
    _editor.dispose();
    super.dispose();
  }

  late final _currentWeights = _weightsFromHoldings(widget.currentValues);

  // Distribute leftover hundredths to the largest remainders so the preset
  // always totals exactly 100%, including for three equal holdings.
  Map<String, int>? _weightsFromHoldings(Map<String, double>? values) {
    if (values == null) return null;
    final positive = values.entries.where((entry) => entry.value > 0).toList();
    if (positive.isEmpty || positive.length > _maxTargets) return null;
    final total = positive.fold<double>(0, (sum, entry) => sum + entry.value);
    if (!total.isFinite) return null;
    const presetWeight = 10000;
    final exact = {
      for (final entry in positive)
        entry.key: entry.value / total * presetWeight
    };
    final weights =
        exact.map((ticker, value) => MapEntry(ticker, value.floor()));
    final ordered = exact.keys.toList()
      ..sort((a, b) {
        final byRemainder =
            (exact[b]! - weights[b]!).compareTo(exact[a]! - weights[a]!);
        return byRemainder == 0 ? a.compareTo(b) : byRemainder;
      });
    final remainder = presetWeight -
        weights.values.fold<int>(0, (sum, weight) => sum + weight);
    for (final ticker in ordered.take(remainder)) {
      weights[ticker] = weights[ticker]! + 1;
    }
    return weights.map((ticker, units) =>
        MapEntry(ticker, units * (_fullWeight ~/ presetWeight)));
  }

  String _percent(int weight) {
    final locale = AppLocalizations.of(context).localeName;
    return NumberFormat.decimalPercentPattern(
      locale: locale,
      decimalDigits: weight % _unitsPerPercent == 0
          ? 0
          : weight % 100 == 0
              ? 2
              : 4,
    ).format(weight / _fullWeight);
  }

  Future<void> _addTicker() async {
    final l = AppLocalizations.of(context);
    final ticker = await _editValue<String>(
      title: l.investmentsAddTicker,
      parse: (input) {
        final symbol = input.trim().toUpperCase();
        return _tickerPattern.hasMatch(symbol) && !_weights.containsKey(symbol)
            ? symbol
            : null;
      },
      invalid: l.investmentsTickerInvalid,
      capitalization: TextCapitalization.characters,
    );
    if (mounted && ticker != null) _editWeights({..._weights, ticker: 0});
  }

  Future<void> _setExactWeight(String ticker, int current) async {
    final l = AppLocalizations.of(context);
    final weight = await _editValue<int>(
      title: ticker,
      initialValue: (current / _unitsPerPercent).toString(),
      suffix: '%',
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      parse: (input) {
        final amount = input.trim();
        if (!_percentPattern.hasMatch(amount)) return null;
        final parsed =
            (double.parse(amount.replaceAll(',', '.')) * _unitsPerPercent)
                .round();
        return parsed <= _fullWeight ? parsed : null;
      },
      invalid: l.investmentsWeightInvalid,
    );
    if (mounted && weight != null) _editWeights({..._weights, ticker: weight});
  }

  Future<T?> _editValue<T>({
    required String title,
    required T? Function(String) parse,
    required String invalid,
    String initialValue = '',
    String? suffix,
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    final l = AppLocalizations.of(context);
    final form = GlobalKey<FormState>();
    var input = initialValue;
    return showDialog<T>(
      context: context,
      builder: (context) {
        void apply() {
          if (form.currentState!.validate()) {
            Navigator.of(context).pop(parse(input));
          }
        }

        return AlertDialog(
          title: Text(title),
          content: Form(
            key: form,
            child: TextFormField(
              autofocus: true,
              initialValue: initialValue,
              keyboardType: keyboard,
              textCapitalization: capitalization,
              decoration: InputDecoration(suffixText: suffix),
              validator: (value) => parse(value ?? '') == null ? invalid : null,
              onChanged: (value) => input = value,
              onFieldSubmitted: (_) => apply(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.commonCancel)),
            FilledButton(onPressed: apply, child: Text(l.commonSave)),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final weights = _weights;
    final tickers = weights.keys.toList();
    final total = weights.values.fold(0, (sum, weight) => sum + weight);
    final remaining = _fullWeight - total;
    final activeTargets = weights.values.where((weight) => weight > 0).length;
    final canSave = remaining == 0 && activeTargets <= _maxTargets;
    final status = canSave
        ? null
        : remaining < 0
            ? l.investmentsTargetsOver(_percent(-remaining))
            : activeTargets > _maxTargets
                ? l.investmentsInvalidTargets
                : l.investmentsTargetsRemaining(_percent(remaining));
    final current = _currentWeights;

    final baseline = _editor.saved.active?.inputs;
    final changes = [
      if (baseline != null)
        for (final ticker in {...baseline.keys, ...weights.keys})
          (
            ticker,
            (weights[ticker] ?? 0) -
                ((baseline[ticker] ?? 0) * _unitsPerPercent).round()
          )
    ]..sort((a, b) => b.$2.abs().compareTo(a.$2.abs()));
    final largest = changes.firstOrNull;
    final points = largest == null ? 0 : largest.$2 / _unitsPerPercent;
    final locale = l.localeName;
    return ScenarioPopGuard(
        editor: _editor,
        child: Scaffold(
          appBar: AppBar(title: Text(l.investmentsTargetAllocation)),
          body: ListView.builder(
            padding: const EdgeInsets.all(SureSpacing.xl),
            itemCount: tickers.length + 3,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: SureSpacing.lg),
                  child: ScenarioControls(
                    editor: _editor,
                    valid: canSave,
                    footer: largest == null || points == 0
                        ? null
                        : Text(l.scenarioAllocationComparison(largest.$1,
                            '${points > 0 ? '+' : ''}${NumberFormat.decimalPattern(locale).format(points)}')),
                  ),
                );
              }
              if (index == tickers.length + 2) {
                return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _addTicker,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(l.investmentsAddTicker),
                  ),
                );
              }
              if (index > 1) {
                final offset = index - 2;
                return Column(children: [
                  _targetRow(tickers[offset], weights[tickers[offset]]!,
                      _colors[offset % _colors.length]),
                  const Divider(height: 1),
                ]);
              }
              return SureCard(
                margin: const EdgeInsets.only(bottom: SureSpacing.lg),
                child: Column(
                  children: [
                    CashFlowDonutChart(
                      size: 152,
                      strokeWidth: 13,
                      semanticLabel: l.investmentsTargetsTotal(_percent(total)),
                      segments: [
                        for (var i = 0; i < tickers.length; i++)
                          DonutSegment(
                              value: weights[tickers[i]]! / 100,
                              color: _colors[i % _colors.length]),
                        if (remaining > 0)
                          DonutSegment(
                              value: remaining / 100,
                              color: palette.surfaceInset),
                      ],
                      center: Text(
                        _percent(total),
                        textAlign: TextAlign.center,
                        style: SureMoney.tabular(theme.headlineSmall),
                      ),
                    ),
                    if (current != null) ...[
                      const SizedBox(height: SureSpacing.sm),
                      TextButton.icon(
                        onPressed: () => _editWeights({
                          for (final ticker in {
                            ...weights.keys,
                            ...current.keys
                          })
                            ticker: current[ticker] ?? 0,
                        }),
                        icon: const Icon(Icons.pie_chart_outline, size: 18),
                        label: Text(l.investmentsUseCurrentWeights),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          bottomNavigationBar: status == null
              ? null
              : SafeArea(
                  top: false,
                  minimum: const EdgeInsets.all(SureSpacing.md),
                  child: Text(status,
                      textAlign: TextAlign.center,
                      style: theme.bodySmall?.copyWith(
                          color: remaining < 0
                              ? palette.destructive
                              : palette.textSecondary)),
                ),
        ));
  }

  Widget _targetRow(String ticker, int weight, Color color) {
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    final name = widget.securities[ticker];
    return Column(
      key: ValueKey(ticker),
      children: [
        Row(
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: SureSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ticker, style: theme.titleSmall),
                  if (name != null && name.isNotEmpty && name != ticker)
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall
                            ?.copyWith(color: palette.textSecondary)),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => _setExactWeight(ticker, weight),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: Text(_percent(weight),
                  style: SureMoney.tabular(theme.labelLarge)),
            ),
          ],
        ),
        Semantics(
          label: ticker,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              tickMarkShape: SliderTickMarkShape.noTickMark,
            ),
            child: Slider(
              value: weight / _unitsPerPercent,
              max: 100,
              divisions: 100,
              activeColor: color,
              semanticFormatterCallback: (value) =>
                  _percent((value * _unitsPerPercent).round()),
              onChanged: (value) => _editWeights(
                  {..._weights, ticker: (value * _unitsPerPercent).round()}),
            ),
          ),
        ),
      ],
    );
  }
}
