import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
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
  });

  final Map<String, String> securities;
  final Map<String, double> initialTargets;
  final Map<String, double>? currentValues;

  @override
  State<AllocationTargetsScreen> createState() =>
      _AllocationTargetsScreenState();
}

class _AllocationTargetsScreenState extends State<AllocationTargetsScreen> {
  static const _fullWeight = 10000;
  static const _maxTargets = 100;
  static final _tickerPattern = RegExp(r'^[A-Z0-9._-]{1,32}$');
  static final _percentPattern = RegExp(r'^\d{1,3}([.,]\d{1,2})?$');
  static const _colors = [
    Color(0xff396bd4),
    Color(0xff078b79),
    Color(0xff9958bf),
    Color(0xffbd720c),
    Color(0xffcb5276),
    Color(0xff548631),
    Color(0xff607490),
  ];

  late final _weights = {
    for (final ticker
        in {...widget.securities.keys, ...widget.initialTargets.keys}.toList()
          ..sort())
      ticker: ((widget.initialTargets[ticker] ?? 0) * 100).round(),
  };
  late final _currentWeights = _weightsFromHoldings(widget.currentValues);

  // Distribute leftover hundredths to the largest remainders so the preset
  // always totals exactly 100%, including for three equal holdings.
  Map<String, int>? _weightsFromHoldings(Map<String, double>? values) {
    if (values == null) return null;
    final positive = values.entries.where((entry) => entry.value > 0).toList();
    if (positive.isEmpty || positive.length > _maxTargets) return null;
    final total = positive.fold<double>(0, (sum, entry) => sum + entry.value);
    if (!total.isFinite) return null;
    final exact = {
      for (final entry in positive) entry.key: entry.value / total * _fullWeight
    };
    final weights =
        exact.map((ticker, value) => MapEntry(ticker, value.floor()));
    final ordered = exact.keys.toList()
      ..sort((a, b) {
        final byRemainder =
            (exact[b]! - weights[b]!).compareTo(exact[a]! - weights[a]!);
        return byRemainder == 0 ? a.compareTo(b) : byRemainder;
      });
    final remainder =
        _fullWeight - weights.values.fold<int>(0, (sum, weight) => sum + weight);
    for (final ticker in ordered.take(remainder)) {
      weights[ticker] = weights[ticker]! + 1;
    }
    return weights;
  }

  String _percent(int weight) {
    final locale = AppLocalizations.of(context).localeName;
    return NumberFormat.decimalPercentPattern(
      locale: locale,
      decimalDigits: weight % 100 == 0 ? 0 : 2,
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
    if (mounted && ticker != null) setState(() => _weights[ticker] = 0);
  }

  Future<void> _setExactWeight(String ticker, int current) async {
    final l = AppLocalizations.of(context);
    final weight = await _editValue<int>(
      title: ticker,
      initialValue: (current / 100).toString(),
      suffix: '%',
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      parse: (input) {
        final amount = input.trim();
        if (!_percentPattern.hasMatch(amount)) return null;
        final parsed =
            (double.parse(amount.replaceAll(',', '.')) * 100).round();
        return parsed <= _fullWeight ? parsed : null;
      },
      invalid: l.investmentsWeightInvalid,
    );
    if (mounted && weight != null) setState(() => _weights[ticker] = weight);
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
    final tickers = _weights.keys.toList();
    final total = _weights.values.fold(0, (sum, weight) => sum + weight);
    final remaining = _fullWeight - total;
    final activeTargets = _weights.values.where((weight) => weight > 0).length;
    final clearing = total == 0 && widget.initialTargets.isNotEmpty;
    final canSave =
        clearing || (remaining == 0 && activeTargets <= _maxTargets);
    final status = clearing || canSave
        ? null
        : remaining < 0
            ? l.investmentsTargetsOver(_percent(-remaining))
            : activeTargets > _maxTargets
                ? l.investmentsInvalidTargets
                : l.investmentsTargetsRemaining(_percent(remaining));
    final current = _currentWeights;

    return Scaffold(
      appBar: AppBar(title: Text(l.investmentsTargetAllocation)),
      body: ListView.builder(
        padding: const EdgeInsets.all(SureSpacing.xl),
        itemCount: tickers.length + 2,
        itemBuilder: (context, index) {
          if (index == tickers.length + 1) {
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _addTicker,
                icon: const Icon(Icons.add, size: 18),
                label: Text(l.investmentsAddTicker),
              ),
            );
          }
          if (index > 0) {
            final offset = index - 1;
            return Column(children: [
              _targetRow(tickers[offset], _colors[offset % _colors.length]),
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
                          value: _weights[tickers[i]]!.toDouble(),
                          color: _colors[i % _colors.length]),
                    if (remaining > 0)
                      DonutSegment(
                          value: remaining.toDouble(),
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
                    onPressed: () => setState(() => _weights
                        .updateAll((ticker, _) => current[ticker] ?? 0)),
                    icon: const Icon(Icons.pie_chart_outline, size: 18),
                    label: Text(l.investmentsUseCurrentWeights),
                  ),
                ],
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
            SureSpacing.xl, SureSpacing.md, SureSpacing.xl, SureSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (status != null)
              Padding(
                padding: const EdgeInsets.only(bottom: SureSpacing.sm),
                child: Text(
                  status,
                  textAlign: TextAlign.center,
                  style: theme.bodySmall?.copyWith(
                      color: remaining < 0
                          ? palette.destructive
                          : palette.textSecondary),
                ),
              ),
            FilledButton(
              onPressed: canSave
                  ? () => Navigator.of(context).pop({
                        for (final entry in _weights.entries)
                          if (entry.value > 0) entry.key: entry.value / 100,
                      })
                  : null,
              child: Text(clearing ? l.investmentsClearTargets : l.commonSave),
            ),
          ],
        ),
      ),
    );
  }

  Widget _targetRow(String ticker, Color color) {
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    final weight = _weights[ticker]!;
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
              value: weight / 100,
              max: 100,
              divisions: 100,
              activeColor: color,
              semanticFormatterCallback: (value) =>
                  _percent((value * 100).round()),
              onChanged: (value) =>
                  setState(() => _weights[ticker] = (value * 100).round()),
            ),
          ),
        ),
      ],
    );
  }
}
