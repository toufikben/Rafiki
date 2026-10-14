import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import '../config/release_config.dart';

/// The result of a purchase attempt, for the paywall to explain itself.
enum PurchaseResult { started, unavailable, productMissing, failed }

/// Google Play billing for AnimAi+.
///
/// Entitlement is derived from what the store says is *currently owned*: a
/// lifetime purchase stays, a lapsed or refunded subscription goes away at the
/// next launch. There is no server, so this is the strongest check available
/// offline.
class PurchaseService {
  static String get premiumId => ReleaseConfig.purchasesConfigured
      ? ReleaseConfig.premiumProductId
      : 'rafiq_premium_lifetime';
  static String get monthlyId => ReleaseConfig.purchasesConfigured
      ? ReleaseConfig.monthlyProductId
      : 'rafiq_monthly';

  static final InAppPurchase _iap = InAppPurchase.instance;
  static StreamSubscription<List<PurchaseDetails>>? _sub;
  static List<ProductDetails> _products = [];
  static bool _isPremium = false;
  static bool _available = false;

  static final StreamController<bool> _entitlement =
      StreamController<bool>.broadcast();

  /// Last purchase error, shown by the paywall.
  static final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  /// True while a purchase flow is in progress.
  static final ValueNotifier<bool> busy = ValueNotifier<bool>(false);

  /// Emits the new entitlement whenever it changes (purchase, restore,
  /// revocation). Broadcast: late subscribers catch up via [isPremium].
  static Stream<bool> get entitlementChanges => _entitlement.stream;

  static bool get isPremium => _isPremium;
  static bool get isAvailable => _available;
  static List<ProductDetails> get products => _products;

  static ProductDetails? productFor(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  static Future<void> init() async {
    if (!ReleaseConfig.purchasesConfigured &&
        !ReleaseConfig.allowTestPurchases) {
      return;
    }
    // Subscribe first: a purchase completed while the app was closed is
    // delivered on this stream as soon as the plugin connects.
    _sub ??= _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onError: (Object e) => lastError.value = '$e',
    );
    _available = await _iap.isAvailable();
    if (!_available) return;

    final response = await _iap.queryProductDetails({premiumId, monthlyId});
    _products = response.productDetails;
    await refreshEntitlement();
  }

  /// Asks the store what the user owns right now and sets the entitlement to
  /// exactly that (granting *or* revoking).
  static Future<void> refreshEntitlement() async {
    if (!_available) return;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final addition =
            _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
        final past = await addition.queryPastPurchases();
        debugPrint('Purchases: ${past.pastPurchases.length} owned on this Play account '
            '(${past.pastPurchases.map((p) => '${p.productID}:${p.status.name}').join(', ')}), '
            'error: ${past.error?.message}');
        if (past.error == null) {
          final owned = past.pastPurchases.any(
            (p) =>
                (p.productID == premiumId || p.productID == monthlyId) &&
                p.status == PurchaseStatus.purchased,
          );
          for (final p in past.pastPurchases) {
            if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          }
          _setPremium(owned);
          return;
        }
      } catch (error) {
        debugPrint('queryPastPurchases failed: $error');
      }
    }
    // Other platforms (or a failed query): restore, which can only grant.
    await _iap.restorePurchases();
  }

  static void _setPremium(bool value) {
    if (_isPremium == value) return;
    _isPremium = value;
    _entitlement.add(value);
  }

  static Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      final ours = p.productID == premiumId || p.productID == monthlyId;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (ours) _setPremium(true);
          lastError.value = null;
          busy.value = false;
        case PurchaseStatus.error:
          lastError.value = p.error?.message ?? 'Purchase failed';
          busy.value = false;
        case PurchaseStatus.canceled:
          busy.value = false;
        case PurchaseStatus.pending:
          busy.value = true;
      }
      if (p.pendingCompletePurchase) {
        await _iap.completePurchase(p);
      }
    }
  }

  static Future<PurchaseResult> buy(String productId) async {
    if (!_available) return PurchaseResult.unavailable;
    final product = productFor(productId);
    if (product == null) return PurchaseResult.productMissing;
    lastError.value = null;
    busy.value = true;
    try {
      // The plugin buys subscriptions through the non-consumable path too.
      await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      return PurchaseResult.started;
    } catch (error) {
      busy.value = false;
      lastError.value = '$error';
      return PurchaseResult.failed;
    }
  }

  static Future<PurchaseResult> buyPremium() => buy(premiumId);

  /// Restores what the Play account owns. Returns true when AnimAi+ is
  /// active afterwards (so the screen can say so either way).
  static Future<bool> restore() async {
    lastError.value = null;
    busy.value = true;
    try {
      await refreshEntitlement();
      // The fallback path delivers restored purchases on the stream.
      if (!_isPremium) await Future<void>.delayed(const Duration(milliseconds: 1500));
    } finally {
      busy.value = false;
    }
    return _isPremium;
  }

  static void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
