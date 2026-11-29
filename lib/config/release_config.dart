import 'package:flutter/foundation.dart';

/// Values are injected at build time with --dart-define.
/// Release builds fail closed when production identifiers are not supplied.
class ReleaseConfig {
  static const adUnitId = String.fromEnvironment('RAFIQ_AD_UNIT_ID');
  static const premiumProductId =
      String.fromEnvironment('RAFIQ_PREMIUM_PRODUCT_ID');
  static const monthlyProductId =
      String.fromEnvironment('RAFIQ_MONTHLY_PRODUCT_ID');

  /// The Play listing URL shown in Settings as copyable text and a QR code.
  /// A build-time override lets a tester point at the internal track without
  /// editing Dart; the default is the public listing for this package name.
  static const storeUrl = String.fromEnvironment(
    'RAFIQ_STORE_URL',
    defaultValue:
        'https://play.google.com/store/apps/details?id=com.animai.rafiq',
  );

  static bool get adsConfigured => adUnitId.trim().isNotEmpty;
  static bool get purchasesConfigured =>
      premiumProductId.trim().isNotEmpty && monthlyProductId.trim().isNotEmpty;

  static bool get allowTestAds => !kReleaseMode && !adsConfigured;
  static bool get allowTestPurchases => !kReleaseMode && !purchasesConfigured;
}
