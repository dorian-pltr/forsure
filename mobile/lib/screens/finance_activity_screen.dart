import '../widgets/sure_refresh_scroll_view.dart';
import 'dart:async';
import '../widgets/sure_status.dart';
import '../widgets/sure_app_bar_title.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../models/portfolio_history.dart';
import '../services/cache_repository.dart';
import '../services/portfolio_reader.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../l10n/app_localizations.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_icon.dart';
import '../theme/sure_colors.dart';
import '../services/portfolio_report.dart';
import '../utils/finance_display.dart';

enum ActivityKind { connections, bills }

class FinanceActivityScreen extends StatefulWidget {
  const FinanceActivityScreen({super.key, required this.kind, this.month});
  final ActivityKind kind;
  final DateTime? month;
  @override
  State<FinanceActivityScreen> createState() => _FinanceActivityState();
}

class _FinanceActivityState extends State<FinanceActivityScreen> {
  final client = http.Client();
  final _cache = CacheRepository.instance;
  late Future<List<JsonRow>> data;
  List<JsonRow>? _cachedRows;
  DateTime? _fetchedAt;

  String get _cacheKey {
    if (widget.kind == ActivityKind.connections) {
      return 'activity:connections';
    }
    final month = isoDay(widget.month ?? DateTime.now()).substring(0, 7);
    return 'activity:bills:$month';
  }

  @override
  void initState() {
    super.initState();
    data = _load();
    _hydrateFromDisk();
  }

  Future<void> _hydrateFromDisk() async {
    final snap = await _cache.read(_cacheKey, allowExpired: true);
    if (!mounted || snap?.payload is! List) return;
    final rows = (snap!.payload as List)
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    if (_cachedRows == null) {
      setState(() {
        _cachedRows = rows;
        _fetchedAt = snap.fetchedAt;
      });
    }
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  Future<List<JsonRow>> _load({bool forceRefresh = false}) async {
    final auth = context.read<AuthProvider>();
    final generation = _cache.generation;
    final key = _cacheKey;
    bool isCurrent() => mounted && generation == _cache.generation && key == _cacheKey;
    if (!forceRefresh) {
      final snap = await _cache.read(key);
      if (!isCurrent()) return [];
      if (snap != null &&
          snap.isFreshAt(DateTime.now()) &&
          snap.payload is List) {
        final rows = (snap.payload as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _cachedRows = rows;
        _fetchedAt = snap.fetchedAt;
        return rows;
      }
    }
    final token = await auth.getValidAccessToken();
    if (!isCurrent()) return [];
    if (token == null) throw StateError('Session');
    final api = PortfolioReader(client, token, cancelled: () => !isCurrent());
    final List<JsonRow> result;
    if (widget.kind == ActivityKind.connections) {
      result = await api.list('provider_connections', {}, key: 'data');
    } else {
      final month = isoDay(widget.month ?? DateTime.now()).substring(0, 7);
      final rows =
          await api.list('recurring_transactions', {'occurrence_month': month});
      result = [
        for (final s in rows)
          if (s['occurrences'] is List && s['bill'] == true)
            for (final o in s['occurrences'])
              {
                ...o as JsonRow,
                'name': s['name'] ?? s['merchant']?['name'] ?? '',
                'account': s['account']?['name']
              }
          else if (s['occurrences'] == null &&
              s['status'] == 'active' &&
              (s['amount_cents'] ?? 0) > 0 &&
              '${s['next_expected_date']}'.startsWith(month))
            {
              'name': s['name'] ?? s['merchant']?['name'] ?? '',
              'account': s['account']?['name'],
              'due_on': s['next_expected_date'],
              'amount_display': s['amount'],
              'state': 'unverified',
              'currency': s['currency']
            }
      ]..sort(
          (a, b) => '${a['due_on'] ?? ''}'.compareTo('${b['due_on'] ?? ''}'));
    }
    if (!isCurrent()) return [];
    _cachedRows = result;
    _fetchedAt = DateTime.now();
    unawaited(_cache.write(
      key,
      result,
      ttl: CacheTtls.activity,
      maxAge: CacheTtls.defaultMaxAge,
      tags: const [CacheTags.activity],
    ));
    return result;
  }

  bool _pullRefreshing = false;

  Future<void> _refresh({bool fromPull = false}) async {
    final next = _load(forceRefresh: true);
    setState(() {
      data = next;
      _pullRefreshing = fromPull;
    });
    try {
      await next;
    } catch (_) {
      // The FutureBuilder displays the error and the retry action.
    } finally {
      if (mounted && identical(data, next)) {
        setState(() => _pullRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        hidden = context.watch<PrivacyProvider>().hidden;
    final isSync = widget.kind == ActivityKind.connections;
    return FutureBuilder<List<JsonRow>>(
      future: data,
      builder: (context, snap) {
        final rows = snap.data ?? _cachedRows;
        final loading = snap.connectionState != ConnectionState.done;
        final expired = snap.error is StateError;
        return Scaffold(
          appBar: AppBar(
            title: SureAppBarTitle(
              title: isSync ? l.providerSync : l.billsDue,
              updatedAt: _fetchedAt,
              isRefreshing: loading,
              showRefreshSpinner: !_pullRefreshing && rows != null,
              refreshFailed: rows != null && snap.hasError,
              onRetry: _refresh,
            ),
          ),
          body: SureRefreshScrollView(
            onRefresh: () => _refresh(fromPull: true),
            slivers: [
              if (rows == null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _pullRefreshing
                      ? const SizedBox.shrink()
                      : loading
                          ? const SureLoading()
                          : expired
                              ? SureStatus(
                                  title: l.transactionEditSessionExpired,
                                  icon: Icons.lock_outline,
                                  onRetry: context.read<AuthProvider>().logout,
                                  actionLabel: l.sessionReconnect,
                                )
                              : SureStatus.loadError(onRetry: _refresh),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                      16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                  sliver: SliverToBoxAdapter(
                    child: SureListGroup(children: [
                      if (rows.isEmpty)
                        SureListRow(
                            title: isSync ? l.noConnections : l.noBills),
                      for (final row in rows)
                        if (isSync)
                          _connection(row, l)
                        else
                          _bill(row, l, hidden),
                    ]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _connection(JsonRow r, AppLocalizations l) {
    final sync = r['sync'], latest = sync?['latest'];
    final date = DateTime.tryParse('${sync?['last_synced_at']}')?.toLocal();
    final attention = r['requires_update'] == true ||
        ['failed', 'stale'].contains(latest?['status']);
    return SureListRow(
        leading: SureIcon(attention ? SureIcons.circleAlert : SureIcons.refresh,
            color: SureColors.of(context).palette.textSecondary),
        title: '${r['name'] ?? r['provider']}',
        subtitle: [
          if (attention) l.toReview,
          if (sync?['status_summary'] != null) '${sync['status_summary']}',
          date == null
              ? l.lastSyncUnknown
              : '${l.lastSync} · ${DateFormat.yMMMd(l.localeName).add_Hm().format(date)}'
        ].join('\n'));
  }

  Widget _bill(JsonRow r, AppLocalizations l, bool hidden) {
    String date(Object? raw) {
      final day = DateTime.tryParse('$raw');
      return day == null ? '—' : DateFormat.yMMMd(l.localeName).format(day);
    }

    final a = (r['allocations'] as List? ?? []).cast<JsonRow>();
    final confirmed = a.where((x) => x['state'] == 'confirmed').toList();
    final status = switch (r['state']) {
      'paid' => confirmed.isEmpty ? l.recordedPaid : l.matched,
      'skipped' => l.skippedBill,
      'missed' || 'overdue' || 'unverified' => l.toReview,
      _ => a.isNotEmpty ? l.toReview : l.planned
    };
    final c = r['currency'] as String?;
    String money(dynamic value, [String? currency]) {
      if (hidden) return '•••';
      final amount = moneyValue(value);
      if (amount == null || !amount.isFinite) return '—';
      final code = currency ?? c;
      return code == null ? '—' : displayMoney(context, amount, code);
    }

    final shown = r['amount_display'] != null
        ? money(r['amount_display'])
        : money(r['amount']);
    return ExpansionTile(
        title: Text('${r['name']}'),
        subtitle: Text('$status · ${date(r['due_on'])}'),
        trailing: Text(shown),
        children: [
          if (r['account'] != null) ListTile(title: Text('${r['account']}')),
          if (a.isEmpty) ListTile(title: Text(l.noLinkedPayment)),
          for (final p in a)
            ListTile(
                title: Text('${p['name']}'),
                subtitle: Text([
                  p['state'] == 'confirmed' ? l.matched : l.toReview,
                  date(p['date']),
                  if (p['account'] != null) '${p['account']}',
                ].join(' · ')),
                trailing: Text(money(p['amount'], p['currency'] as String?))),
        ]);
  }
}
