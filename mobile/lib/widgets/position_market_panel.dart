import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../models/portfolio_history.dart';
import '../services/security_market_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import 'money_text.dart';
import 'sure_card.dart';
import 'sure_chart_periods.dart';
import 'sure_list_group.dart';
import 'sure_spinner.dart';
import 'sure_time_series_chart.dart';

class PositionMarketPanel extends StatefulWidget {
  const PositionMarketPanel({
    super.key,
    required this.securityId,
    required this.currency,
    required this.service,
    required this.accessToken,
    required this.hidden,
    required this.range,
    required this.selectedDays,
    required this.onRangeChanged,
    this.accountId,
  });

  final String securityId, currency;
  final String? accountId;
  final SecurityMarketService service;
  final Future<String?> Function() accessToken;
  final bool hidden;
  final DateTimeRange range;
  final int? selectedDays;
  final void Function(DateTimeRange range, int? days) onRangeChanged;

  @override
  State<PositionMarketPanel> createState() => _PositionMarketPanelState();
}

class _PositionMarketPanelState extends State<PositionMarketPanel>
    with AutomaticKeepAliveClientMixin {
  late final int _session;
  late final DateTime _today = dayOf(DateTime.now());
  int _request = 0;
  bool _loading = true;
  bool _failed = false;
  SecurityQuoteSeries? _quotes;
  SecurityProfile? _profile;

  @override
  void initState() {
    super.initState();
    _session = widget.service.generation;
    _loadQuotes();
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant PositionMarketPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.range != oldWidget.range) _loadQuotes();
  }

  bool get _sessionActive => mounted && widget.service.generation == _session;

  @override
  bool get wantKeepAlive => true;

  Future<void> _loadProfile() async {
    try {
      final token = await widget.accessToken();
      if (!_sessionActive || token == null) return;
      final profile = await widget.service.profile(widget.securityId, token);
      if (_sessionActive) setState(() => _profile = profile);
    } catch (_) {
      // Metadata is optional and its availability does not affect the chart.
    }
  }

  Future<void> _loadQuotes({bool refresh = false}) async {
    final request = ++_request;
    final start = widget.range.start, end = widget.range.end;
    bool current() => _sessionActive && request == _request;

    setState(() {
      _loading = true;
      _failed = false;
      if (!refresh) _quotes = null;
    });
    try {
      final cached = await widget.service.cachedQuotes(
          widget.securityId, widget.currency, start, end,
          accountId: widget.accountId);
      if (!current()) return;
      if (cached != null) setState(() => _quotes = cached);
      final token = await widget.accessToken();
      if (!current()) return;
      if (token == null) throw StateError('Session unavailable');
      final quotes = await widget.service.quotes(
          widget.securityId, widget.currency, start, end, token,
          forceRefresh: refresh, accountId: widget.accountId);
      if (current()) setState(() => _quotes = quotes);
    } catch (_) {
      if (current()) setState(() => _failed = true);
    } finally {
      if (current()) setState(() => _loading = false);
    }
  }

  Future<void> _pickDates() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      initialDateRange: widget.range,
    );
    if (!_sessionActive || selected == null) return;
    widget.onRangeChanged(
      DateTimeRange(start: dayOf(selected.start), end: dayOf(selected.end)),
      null,
    );
  }

  Future<void> _openWebsite(Uri website) async {
    final opened =
        await launchUrl(website, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(AppLocalizations.of(context).settingsContactOpenLinkError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_sessionActive) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    final quoteCurrency = _quotes?.currency ?? widget.currency;
    final quotes = _quotes?.points;
    final title = _quotes?.usesValuations == true
        ? l.positionValuationHistory
        : l.positionClosingPrices;
    final profile = _profile;
    final start = widget.range.start, end = widget.range.end;
    final custom = widget.selectedDays == null ? widget.range : null;
    final format = DateFormat.yMMMd(l.localeName);
    final priceFormat =
        NumberFormat.simpleCurrency(locale: l.localeName, name: quoteCurrency)
          ..maximumFractionDigits = 4;
    String money(double value) => priceFormat.format(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SureCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (custom != null) ...[
              Text(
                  '${format.format(custom.start)} – ${format.format(custom.end)}',
                  style:
                      theme.bodySmall?.copyWith(color: palette.textSecondary)),
              const SizedBox(height: SureSpacing.sm),
            ],
            if (widget.hidden) ...[
              Text(title, style: theme.labelLarge),
              Text('••••', style: theme.headlineMedium),
            ] else if (quotes != null && quotes.isNotEmpty) ...[
              SureTimeSeriesChart(
                key: ValueKey(widget.range),
                plotKey: const ValueKey('position-price-plot'),
                label: title,
                start: start,
                end: end,
                headerNote:
                    quoteCurrency == widget.currency ? null : quoteCurrency,
                formatValue: money,
                showEstimatedGaps: true,
                points: [
                  for (final quote in quotes)
                    (date: quote.date, value: quote.price)
                ],
              ),
              if (quotes.length > 1) ...[
                const SizedBox(height: SureSpacing.lg),
                Wrap(
                  spacing: SureSpacing.xl,
                  runSpacing: SureSpacing.sm,
                  children: [
                    _extreme(
                        l.positionPriceLow,
                        quotes.reduce((a, b) => a.price <= b.price ? a : b),
                        money,
                        format,
                        theme),
                    _extreme(
                        l.positionPriceHigh,
                        quotes.reduce((a, b) => a.price >= b.price ? a : b),
                        money,
                        format,
                        theme),
                  ],
                ),
              ],
            ] else ...[
              Text(l.positionClosingPrices, style: theme.labelLarge),
              if (!_loading && !_failed) Text(l.positionNoQuotes),
            ],
            if (_loading && (quotes?.isEmpty ?? true) && !widget.hidden)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: SureSpacing.md),
                child: Center(child: SureSpinner(size: 18)),
              ),
            if (_failed && !widget.hidden)
              Wrap(
                  spacing: SureSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l.positionQuotesLoadFailed, style: theme.bodySmall),
                    TextButton(
                        onPressed: () => _loadQuotes(refresh: true),
                        child: Text(l.transactionsListRetry)),
                  ]),
          ]),
        ),
        _periodSelector(l, custom),
        if (profile != null &&
            (profile.exchange != null ||
                profile.countryCode != null ||
                profile.website != null)) ...[
          const SizedBox(height: SureSpacing.lg),
          SureListGroup(header: l.positionSecurityInfo, children: [
            if (profile.exchange case final String exchange)
              SureListRow(title: l.positionExchange, subtitle: exchange),
            if (profile.countryCode case final String country)
              SureListRow(title: l.positionCountry, subtitle: country),
            if (profile.website case final Uri website)
              SureListRow(
                  title: l.positionWebsite,
                  subtitle: website.host,
                  trailing: const Icon(Icons.open_in_new_outlined, size: 18),
                  onTap: () => _openWebsite(website)),
          ]),
        ],
      ],
    );
  }

  Widget _periodSelector(AppLocalizations l, DateTimeRange? custom) {
    final palette = SureColors.of(context).palette;
    return SureChartPeriods<int>(
      periods: {
        7: l.performanceWeekShort,
        30: l.positionPriceMonthShort,
        90: l.positionPriceQuarterShort,
        365: l.performanceYearShort,
      },
      selected: widget.selectedDays,
      onChanged: (days) {
        if (widget.selectedDays == days) return;
        widget.onRangeChanged(
          DateTimeRange(
            start: _today.subtract(Duration(days: days - 1)),
            end: _today,
          ),
          days,
        );
      },
      calendar: Semantics(
        selected: custom != null,
        child: IconButton(
          tooltip: l.customDates,
          onPressed: _pickDates,
          icon: Icon(Icons.date_range_outlined,
              size: 18,
              color: custom != null ? palette.info : palette.textSecondary),
        ),
      ),
    );
  }

  Widget _extreme(String label, SecurityQuote quote,
          String Function(double) money, DateFormat format, TextTheme theme) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: theme.labelMedium),
        Text(money(quote.price), style: SureMoney.tabular(theme.titleSmall)),
        Text(format.format(quote.date), style: theme.bodySmall),
      ]);
}
