import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/config/release_config.dart';

void main() {
  test('live ads only in release builds; products always the real ones', () {
    // Tests run in debug: the real ad unit must never be used here.
    expect(ReleaseConfig.adsConfigured, equals(kReleaseMode));
    expect(ReleaseConfig.allowTestAds, equals(!kReleaseMode));
    expect(ReleaseConfig.premiumProductId, 'rafiq_premium_lifetime');
    expect(ReleaseConfig.monthlyProductId, 'rafiq_monthly');
    expect(ReleaseConfig.purchasesConfigured, isTrue);
    expect(ReleaseConfig.allowTestPurchases, isFalse);
  });
}
