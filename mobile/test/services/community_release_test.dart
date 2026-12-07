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
}
