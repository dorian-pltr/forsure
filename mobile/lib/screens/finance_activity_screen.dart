import 'dart:async';
import '../widgets/sure_status.dart';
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
      setState(() => _cachedRows = rows);
    }
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  Future<List<JsonRow>> _load({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final snap = await _cache.read(_cacheKey);
      if (snap != null &&
          snap.isFreshAt(DateTime.now()) &&
          snap.payload is List) {
        final rows = (snap.payload as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _cachedRows = rows;
        return rows;
      }
    }
    final token = await context.read<AuthProvider>().getValidAccessToken();
    if (token == null) throw StateError('Session');
    final api = PortfolioReader(client, token);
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
      ]..sort((a, b) =>
          '${a['due_on'] ?? ''}'.compareTo('${b['due_on'] ?? ''}'));
    }
    _cachedRows = result;
    unawaited(_cache.write(
      _cacheKey,
      result,
      ttl: CacheTtls.activity,
      maxAge: CacheTtls.defaultMaxAge,
      tags: const [CacheTags.activity],
    ));
    return result;
  }

  Future<void> _refresh() async {
    final next = _load(forceRefresh: true);
    setState(() => data = next);
    try {
      final result = await next;
      _cachedRows = result;
    } catch (_) {/* Shown by builder. */}
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        hidden = context.watch<PrivacyProvider>().hidden;
    final isSync = widget.kind == ActivityKind.connections;
    return Scaffold(
        appBar: AppBar(title: Text(isSync ? l.providerSync : l.billsDue)),
        body: FutureBuilder<List<JsonRow>>(
            future: data,
            builder: (context, snap) {
              if (snap.hasData) _cachedRows = snap.data;
              final rows = snap.data ?? _cachedRows;
              if (snap.connectionState != ConnectionState.done && rows == null)
                return const SureLoading();
              if (snap.hasError && rows == null)
                return SureStatus(title:snap.error is StateError ? l.transactionEditSessionExpired : l.activityUnavailable,onRetry:_refresh);
              final list = rows ?? [];
              return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                          16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                      children: [
                        SureListGroup(children: [
                          if (list.isEmpty)
                            SureListRow(
                                title: isSync ? l.noConnections : l.noBills),
                          for (final row in list)
                            if (isSync)
                              _connection(row, l)
                            else
                              _bill(row, l, hidden),
                        ])
                      ]));
            }));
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
    final c = (r['currency'] as String?) ?? 'EUR';
    String money(dynamic value) {
      if (hidden) return '•••';
      final amount = moneyValue(value);
      if (amount == null || !amount.isFinite) return '—';
      return displayMoney(context, amount, c);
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
                trailing: Text(money(p['amount']))),
        ]);
  }
}
