import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

const communityDistribution = bool.fromEnvironment('SURE_COMMUNITY_BUILD');

class CommunityRelease {
  const CommunityRelease(this.version, this.notes);

  final String version;
  final String notes;

  static Future<CommunityRelease?> availableUpdate() async {
    final installed = await PackageInfo.fromPlatform();
    final response = await http
        .get(Uri.parse(
          'https://raw.githubusercontent.com/dorian-pltr/forsure/ios-community/source.json',
        ))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw StateError('Release feed unavailable');
    }
    final source = jsonDecode(response.body) as Map<String, dynamic>;
    final app = (source['apps'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere(
            (entry) => entry['bundleIdentifier'] == installed.packageName);
    final latest = (app['versions'] as List).first as Map<String, dynamic>;
    final version = latest['version'] as String;
    final build = int.parse(latest['buildVersion'].toString());
    final localBuild = int.parse(installed.buildNumber);
    if (!isNewer(version, build, installed.version, localBuild)) return null;
    final displayVersion =
        _isLegacyCalver(version) ? '$version.$build' : version;
    return CommunityRelease(
      displayVersion,
      latest['localizedDescription'] as String? ?? '',
    );
  }

  static bool _isLegacyCalver(String version) {
    final parts = version.split('.').map(int.parse).toList();
    return parts.isNotEmpty && parts.first >= 2000;
  }

  static bool isNewer(
      String version, int build, String installed, int installedBuild) {
    final next = version.split('.').map(int.parse).toList();
    final current = installed.split('.').map(int.parse).toList();
    // SemVer releases (1.0.0+) supersede legacy upstream-mirrored CalVer (2026.x).
    final nextEpoch = next.isNotEmpty && next.first >= 2000 ? 0 : 1;
    final currentEpoch = current.isNotEmpty && current.first >= 2000 ? 0 : 1;
    if (nextEpoch != currentEpoch) return nextEpoch > currentEpoch;
    final parts = next.length > current.length ? next.length : current.length;
    for (var i = 0; i < parts; i++) {
      final a = i < next.length ? next[i] : 0;
      final b = i < current.length ? current[i] : 0;
      if (a != b) return a > b;
    }
    return build > installedBuild;
  }
}
