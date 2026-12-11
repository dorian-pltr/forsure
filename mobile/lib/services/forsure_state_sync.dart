import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/fee_analysis.dart';
import '../models/scenario_set.dart';
import '../models/wealth_projection.dart';
import 'api_config.dart';
import 'connectivity_service.dart';
import 'fee_config_storage.dart';
import 'projection_storage.dart';

enum ForSureSection {
  targets('targets'),
  projections('projections'),
  allocationScenarios('allocation_scenarios'),
  fireScenarios('fire_scenarios'),
  fees('fee_config');

  const ForSureSection(this.key);
  final String key;
}

enum ForSureSaveResult { saved, unavailable, conflict }

Map<String, double>? parseTargetPreferences(String text) {
  final targets = <String, double>{};
  final pattern =
      RegExp(r'^([A-Za-z0-9._-]+)\s*=\s*(\d+(?:[.,]\d{1,2})?)\s*%?$');
  for (final line in text.split('\n').map((line) => line.trim())) {
    if (line.isEmpty) continue;
    final match = pattern.firstMatch(line);
    if (match == null) return null;
    final ticker = match[1]!.toUpperCase();
    final percent = double.parse(match[2]!.replaceAll(',', '.'));
    if (targets.containsKey(ticker) || percent > 100) return null;
    targets[ticker] = percent;
  }
  final total = targets.values.fold<double>(0, (sum, value) => sum + value);
  return targets.isEmpty || (total - 100).abs() < 0.0001 ? targets : null;
}

class ForSureRemoteState {
  const ForSureRemoteState([this._data = const {}]);
  final Map<String, dynamic> _data;

  int revision(ForSureSection section) {
    final revisions = _data['section_revisions'];
    final revision = revisions is Map ? revisions[section.key] : null;
    return revision is int && revision > 0 ? revision : 0;
  }

  bool get supportsRevisions => _data['section_revisions'] is Map;

  ScenarioSet<Map<String, double>> get allocation =>
      allocationScenarios(_data['allocation_scenarios'] ?? _data['targets']);

  ScenarioSet<ProjectionInputs> get fire =>
      fireScenarios(_data['fire_scenarios'] ?? _data['projections']);

  Map<String, double> get targets => allocation.active?.inputs ?? {};
  List<ProjectionInputs> get projections =>
      fire.scenarios.map((scenario) => scenario.inputs).toList();

  FeeRateConfig get feeConfig => FeeRateConfig.fromJson(_data['fee_config']);

  Map<String, dynamic> toJson() => {
        if (supportsRevisions) 'section_revisions': _data['section_revisions'],
        for (final section in ForSureSection.values)
          if (_data.containsKey(section.key)) section.key: _data[section.key],
      };
}

typedef _StateResponse = ({int status, ForSureRemoteState? state});

/// The authenticated session owns one cache. Supported servers accept changes
/// before the cache and displayed preferences are replaced by their response.
class ForSurePreferences extends ChangeNotifier with WidgetsBindingObserver {
  ForSurePreferences({
    required this.baseUrl,
    required this.identity,
    required this.accessToken,
    required this.sessionActive,
    this.connectivity,
    http.Client? client,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null {
    if (connectivity != null) {
      WidgetsBinding.instance.addObserver(this);
      connectivity!.addListener(_connectionChanged);
    }
  }

  final String baseUrl, identity;
  final Future<String?> Function() accessToken;
  final bool Function() sessionActive;
  final ConnectivityService? connectivity;
  final http.Client _client;
  final bool _ownsClient;
  String get _scope => '$baseUrl.$identity';
  String get _cacheKey => 'forsure_preferences.$_scope';
  _StateResponse get _unavailable => (status: 0, state: null);
  Future<void> _tail = Future.value();
  ForSureRemoteState _state = const ForSureRemoteState();
  ForSureRemoteState get state => _state;
  bool _loaded = false;
  bool _localOnly = false;
  bool _disposed = false;
  bool get _active => !_disposed && sessionActive();

  void _connectionChanged() {
    if (connectivity!.isOnline) unawaited(refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @override
  void dispose() {
    _disposed = true;
    if (connectivity != null) {
      connectivity!.removeListener(_connectionChanged);
      WidgetsBinding.instance.removeObserver(this);
    }
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Future<T> _serialize<T>(Future<T> Function() work) {
    final next = _tail.then((_) => work());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<void> _load(SharedPreferences prefs) async {
    if (_loaded) return;
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      try {
        final decoded = jsonDecode(cached) as Map<String, dynamic>;
        _localOnly = decoded['local_only'] == true;
        _state = ForSureRemoteState(decoded);
        _loaded = true;
      } catch (_) {
        // Recover an unreadable cache from the old preferences or the server.
      }
    }
    if (!_loaded) {
      final targets = parseTargetPreferences(
              prefs.getString('investment_targets.$_scope') ?? '') ??
          {};
      final projections = await ProjectionStorage(_scope).loadScenarios();
      final fees = await FeeConfigStorage(_scope).load();
      _state = ForSureRemoteState({
        if (targets.isNotEmpty) 'targets': targets,
        if (projections.isNotEmpty)
          'projections': [
            for (final scenario in projections) scenario.toJson()
          ],
        if (fees.securityTerOverrides.isNotEmpty ||
            fees.accountWrapperFees.isNotEmpty)
          'fee_config': fees.toJson(),
      });
      _loaded = true;
    }
    if (_active) notifyListeners();
  }

  Future<bool> _replace(SharedPreferences prefs, ForSureRemoteState next,
      {bool localOnly = false}) async {
    if (!_active) return false;
    final encoded =
        jsonEncode({...next.toJson(), if (localOnly) 'local_only': true});
    bool cached;
    try {
      cached = await prefs.setString(_cacheKey, encoded);
    } catch (_) {
      cached = false;
    }
    if (!_active || (localOnly && !cached)) return false;
    _state = next;
    _localOnly = localOnly;
    notifyListeners();
    if (cached) {
      for (final key in [
        'investment_targets.$_scope',
        'wealth_projections.$_scope',
        'fee_config.$_scope'
      ]) {
        try {
          await prefs.remove(key);
        } catch (_) {
          // The consolidated record takes precedence on the next launch.
        }
      }
    }
    return true;
  }

  Future<_StateResponse> _request({Map<String, dynamic>? patch}) async {
    if (!_active || connectivity?.isOffline == true) return _unavailable;
    try {
      final token = await accessToken();
      if (token == null || !_active) return _unavailable;
      final url = Uri.parse('$baseUrl/api/v1/forsure_state');
      final headers = ApiConfig.getAuthHeaders(token);
      if (patch != null) headers['Content-Type'] = 'application/json';
      final response = await (patch == null
              ? _client.get(url, headers: headers)
              : _client.put(url, headers: headers, body: jsonEncode(patch)))
          .timeout(const Duration(seconds: 10));
      if (!_active) return _unavailable;
      if (response.statusCode != 200) {
        return (status: response.statusCode, state: null);
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic> || decoded['schema_version'] != 1) {
        return _unavailable;
      }
      return (status: 200, state: ForSureRemoteState(decoded));
    } catch (_) {
      return _unavailable;
    }
  }

  Future<void> refresh() => _serialize(() async {
        if (!_active) return;
        try {
          final prefs = await SharedPreferences.getInstance();
          await _load(prefs);
          await _pull(prefs);
        } catch (_) {
          // Connection failures leave the last confirmed state readable.
        }
      });

  Future<void> _pull(SharedPreferences prefs) async {
    final result = await _request();
    final remote = result.state;
    if (remote == null) {
      if (!_state.supportsRevisions &&
          const [404, 405, 501].contains(result.status)) {
        await _replace(prefs, _state, localOnly: true);
      }
      return;
    }
    if (!remote.supportsRevisions) {
      // An older add-on has no way to distinguish blank from explicitly reset.
      // Preserve unmigrated preferences until the revision-aware API is available.
      final remoteData = remote.toJson();
      if (remote.targets.isEmpty) remoteData.remove('targets');
      if (remote.projections.isEmpty) remoteData.remove('projections');
      if (remote.feeConfig.securityTerOverrides.isEmpty &&
          remote.feeConfig.accountWrapperFees.isEmpty) {
        remoteData.remove('fee_config');
      }
      final merged = {..._state.toJson(), ...remoteData}
        ..remove('section_revisions');
      await _replace(prefs, ForSureRemoteState(merged));
      return;
    }
    if (!_state.supportsRevisions) {
      final local = _state.toJson();
      final seed = {
        for (final section in ForSureSection.values)
          if (remote.revision(section) == 0 &&
              local.containsKey(section.key) &&
              !(section == ForSureSection.targets &&
                  local.containsKey('allocation_scenarios')) &&
              !(section == ForSureSection.projections &&
                  local.containsKey('fire_scenarios')))
            section.key: local[section.key],
      };
      if (seed.isNotEmpty) {
        final imported = await _request(patch: {
          ...seed,
          'if_section_revisions': {for (final key in seed.keys) key: 0},
        });
        if (imported.state != null) {
          await _replace(prefs, imported.state!);
        } else if (imported.status == 409) {
          // Refresh the winner and still allow unrelated sections to migrate.
          final latest = (await _request()).state;
          if (latest != null) {
            final remaining = {
              for (final section in ForSureSection.values)
                if (latest.revision(section) == 0 &&
                    seed.containsKey(section.key))
                  section.key: seed[section.key],
            };
            if (remaining.isEmpty) {
              await _replace(prefs, latest);
            } else {
              final retry = await _request(patch: {
                ...remaining,
                'if_section_revisions': {
                  for (final key in remaining.keys) key: 0
                },
              });
              if (retry.state != null) await _replace(prefs, retry.state!);
            }
          }
        }
        return;
      }
    }
    await _replace(prefs, remote);
  }

  Future<ForSureSaveResult> save(ForSureSection section, Object value,
          {required int expectedRevision}) =>
      _serialize(() async {
        if (!_active) return ForSureSaveResult.unavailable;
        try {
          final prefs = await SharedPreferences.getInstance();
          await _load(prefs);
          if (_localOnly || !_state.supportsRevisions) await _pull(prefs);
          if (_localOnly) {
            final saved = await _replace(prefs,
                ForSureRemoteState({..._state.toJson(), section.key: value}),
                localOnly: true);
            return saved
                ? ForSureSaveResult.saved
                : ForSureSaveResult.unavailable;
          }
          if (!_state.supportsRevisions) return ForSureSaveResult.unavailable;
          if (_state.revision(section) != expectedRevision) {
            return ForSureSaveResult.conflict;
          }
          final result = await _request(patch: {
            section.key: value,
            'if_section_revisions': {section.key: expectedRevision},
          });
          if (result.state != null && await _replace(prefs, result.state!)) {
            return ForSureSaveResult.saved;
          }
          if (result.status == 409) {
            await _pull(prefs);
            return ForSureSaveResult.conflict;
          }
        } catch (_) {
          // No server acknowledgement means no cached update.
        }
        return ForSureSaveResult.unavailable;
      });
}
