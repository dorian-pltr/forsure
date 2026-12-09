import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/services/community_release.dart';

void main() {
  test('Community builds advance independently of the upstream version', () {
    expect(
        CommunityRelease.isNewer('2026.11.30', 20, '2026.11.30', 19), isTrue);
    expect(
        CommunityRelease.isNewer('2026.11.30', 19, '2026.11.30', 19), isFalse);
    expect(CommunityRelease.isNewer('2026.11.30', 19, '2026.12.1', 1), isFalse);
  });

  test('SemVer releases supersede legacy CalVer and follow SemVer ordering',
      () {
    expect(CommunityRelease.isNewer('1.0.0', 30, '2026.12.8', 29), isTrue);
    expect(CommunityRelease.isNewer('2026.12.9', 31, '1.0.0', 30), isFalse);
    expect(CommunityRelease.isNewer('1.0.1', 31, '1.0.0', 30), isTrue);
    expect(CommunityRelease.isNewer('1.1.0', 31, '1.0.9', 35), isTrue);
    expect(CommunityRelease.isNewer('1.0.0', 31, '1.0.0', 30), isTrue);
    expect(CommunityRelease.isNewer('1.0.0', 30, '1.0.0', 30), isFalse);
    expect(CommunityRelease.isNewer('1.0.0', 30, '1.1.0', 31), isFalse);
  });
}
