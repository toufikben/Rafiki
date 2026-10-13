import 'package:flutter/foundation.dart';

/// Production identifiers. They are public (they ship inside every APK), so
/// they live here as defaults; --dart-define still overrides them.
///
/// Ads use the real unit only in release builds: AdMob forbids serving live
/// ads to the developer's own test installs, so debug builds get Google's
/// test unit.
class ReleaseConfig {
  static const _prodAdUnitId = 'ca-app-pub-2934454612171100/4957647277';
  static const _prodPremiumProductId = 'rafiq_premium_lifetime';
  static const _prodMonthlyProductId = 'rafiq_monthly';

  static const adUnitId = String.fromEnvironment(
    'RAFIQ_AD_UNIT_ID',
    defaultValue: kReleaseMode ? _prodAdUnitId : '',
  );
  static const premiumProductId = String.fromEnvironment(
    'RAFIQ_PREMIUM_PRODUCT_ID',
    defaultValue: _prodPremiumProductId,
  );
  static const monthlyProductId = String.fromEnvironment(
    'RAFIQ_MONTHLY_PRODUCT_ID',
    defaultValue: _prodMonthlyProductId,
  );

  static bool get adsConfigured => adUnitId.trim().isNotEmpty;
  static bool get purchasesConfigured =>
      premiumProductId.trim().isNotEmpty && monthlyProductId.trim().isNotEmpty;

  static bool get allowTestAds => !kReleaseMode && !adsConfigured;
  static bool get allowTestPurchases => !kReleaseMode && !purchasesConfigured;
}
