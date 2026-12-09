import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../models/portfolio_history.dart';
import '../services/security_market_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import 'money_text.dart';
import 'sure_card.dart';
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
  });

  final String securityId, currency;
  final SecurityMarketService service;
  final Future<String?> Function() accessToken;
  final bool hidden;

  @override
  State<PositionMarketPanel> createState() => _PositionMarketPanelState();
}

class _PositionMarketPanelState extends State<PositionMarketPanel>
    with AutomaticKeepAliveClientMixin {
  late final int _session;
  late final DateTime _today = dayOf(DateTime.now());
  int _days = 30;
  DateTimeRange? _customRange;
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

  bool get _sessionActive => mounted && widget.service.generation == _session;

  @override
  bool get wantKeepAlive => true;

  ({DateTime start, DateTime end}) get _range => (
        start:
            _customRange?.start ?? _today.subtract(Duration(days: _days - 1)),
        end: _customRange?.end ?? _today,
      );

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
    final (:start, :end) = _range;
    bool current() => _sessionActive && request == _request;

    setState(() {
      _loading = true;
      _failed = false;
      if (!refresh) _quotes = null;
    });
    try {
      final cached = await widget.service
          .cachedQuotes(widget.securityId, widget.currency, start, end);
      if (!current()) return;
      if (cached != null) setState(() => _quotes = cached);
      final token = await widget.accessToken();
      if (!current()) return;
      if (token == null) throw StateError('Session unavailable');
      final quotes = await widget.service.quotes(
          widget.securityId, widget.currency, start, end, token,
          forceRefresh: refresh);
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
      initialDateRange: _customRange,
    );
    if (!_sessionActive || selected == null) return;
    _customRange =
        DateTimeRange(start: dayOf(selected.start), end: dayOf(selected.end));
    await _loadQuotes();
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
    final profile = _profile;
    final custom = _customRange;
    final (:start, :end) = _range;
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
              Text(l.positionClosingPrices, style: theme.labelLarge),
              Text('••••', style: theme.headlineMedium),
            ] else if (quotes != null && quotes.isNotEmpty) ...[
              SureTimeSeriesChart(
                key: ValueKey((_days, custom)),
                plotKey: const ValueKey('position-price-plot'),
                label: l.positionClosingPrices,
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
        _periodSelector(l, palette, theme, custom),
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

  Widget _periodSelector(
    AppLocalizations l,
    SureTokenPalette palette,
    TextTheme theme,
    DateTimeRange? custom,
  ) {
    final quickPeriods = <(int, String)>[
      (7, l.performanceWeekShort),
      (30, l.positionPriceMonthShort),
      (90, l.positionPriceQuarterShort),
      (365, l.performanceYearShort),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: SureSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 2,
              runSpacing: 4,
              children: [
                for (final p in quickPeriods)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      if (custom == null && _days == p.$1) return;
                      _days = p.$1;
                      _customRange = null;
                      _loadQuotes();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: custom == null && _days == p.$1
                            ? palette.surfaceInset
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        p.$2,
                        style: theme.labelMedium?.copyWith(
                          fontWeight: custom == null && _days == p.$1
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: custom == null && _days == p.$1
                              ? palette.textPrimary
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Tooltip(
            message: l.customDates,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _pickDates,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Icon(
                  Icons.date_range_outlined,
                  size: 17,
                  color: custom != null
                      ? palette.textPrimary
                      : palette.textSecondary,
                ),
              ),
            ),
          ),
        ],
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
