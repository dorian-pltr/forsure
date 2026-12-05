import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../models/portfolio_history.dart';
import '../services/portfolio_reader.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../l10n/app_localizations.dart';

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
  late Future<List<JsonRow>> data = _load();
  @override
  void dispose() {
    client.close();
    super.dispose();
  }

  Future<List<JsonRow>> _load() async {
    final token = await context.read<AuthProvider>().getValidAccessToken();
    if (token == null) throw StateError('Session');
    final api = PortfolioReader(client, token);
    if (widget.kind == ActivityKind.connections)
      return api.list('provider_connections', {}, key: 'data');
    final month = isoDay(widget.month ?? DateTime.now()).substring(0, 7);
    final rows =
        await api.list('recurring_transactions', {'occurrence_month': month});
    return [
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
    ]..sort((a, b) => a['due_on'].compareTo(b['due_on']) as int);
  }

  Future<void> _refresh() async {
    setState(() => data = _load());
    try {
      await data;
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
              if (snap.connectionState != ConnectionState.done)
                return const Center(child: CircularProgressIndicator());
              if (snap.hasError)
                return Center(
                    child: TextButton(
                        onPressed: _refresh, child: Text(l.commonTryAgain)));
              final rows = snap.data ?? [];
              return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (rows.isEmpty)
                          ListTile(
                              title:
                                  Text(isSync ? l.noConnections : l.noBills)),
                        for (final row in rows)
                          if (isSync)
                            _connection(row, l)
                          else
                            _bill(row, l, hidden),
                      ]));
            }));
  }

  Widget _connection(JsonRow r, AppLocalizations l) {
    final sync = r['sync'], latest = sync?['latest'];
    final date = DateTime.tryParse('${sync?['last_synced_at']}')?.toLocal();
    final attention = r['requires_update'] == true ||
        ['failed', 'stale'].contains(latest?['status']);
    return ListTile(
        leading: Icon(attention ? Icons.warning_amber : Icons.sync),
        title: Text('${r['name'] ?? r['provider']}'),
        subtitle: Text([
          if (attention) l.toReview,
          if (sync?['status_summary'] != null) '${sync['status_summary']}',
          date == null
              ? l.lastSyncUnknown
              : '${l.lastSync} · ${DateFormat.yMMMd().add_Hm().format(date)}'
        ].join('\n')));
  }

  Widget _bill(JsonRow r, AppLocalizations l, bool hidden) {
    final a = (r['allocations'] as List? ?? []).cast<JsonRow>();
    final confirmed = a.where((x) => x['state'] == 'confirmed').toList();
    final status = switch (r['state']) {
      'paid' => confirmed.isEmpty ? l.recordedPaid : l.matched,
      'skipped' => l.skippedBill,
      'missed' || 'overdue' || 'unverified' => l.toReview,
      _ => a.isNotEmpty ? l.toReview : l.planned
    };
    final c = r['currency'] as String;
    String money(dynamic value) {
      if (hidden) return '•••';
      final amount = double.tryParse('$value');
      if (amount == null || !amount.isFinite) return '—';
      return NumberFormat.simpleCurrency(
              name: c, locale: Localizations.localeOf(context).toString())
          .format(amount);
    }

    final shown = r['amount_display'] != null
        ? (hidden ? '•••' : '${r['amount_display']}')
        : money(r['amount']);
    return ExpansionTile(
        title: Text('${r['name']}'),
        subtitle: Text('$status · ${r['due_on']}'),
        trailing: Text(shown),
        children: [
          if (r['account'] != null) ListTile(title: Text('${r['account']}')),
          if (a.isEmpty) ListTile(title: Text(l.noLinkedPayment)),
          for (final p in a)
            ListTile(
                title: Text('${p['name']}'),
                subtitle: Text(
                    '${p['state'] == 'confirmed' ? l.matched : l.toReview} · ${p['date']} · ${p['account']}'),
                trailing: Text(money(p['amount']))),
        ]);
  }
}
