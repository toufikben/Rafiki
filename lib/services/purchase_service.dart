import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import '../config/release_config.dart';
import 'entitlement_store.dart';
import 'trial_store.dart';

/// The result of a purchase attempt, for the paywall to explain itself.
enum PurchaseResult { started, unavailable, productMissing, failed }

/// Google Play billing for AnimAi+.
///
/// Entitlement is derived from what the store says is *currently owned*: a
/// lifetime purchase stays, a lapsed or refunded subscription goes away at the
/// next launch. There is no server, so this is the strongest check available
/// offline.
///
/// **[isPremium] is the only authority in the app.** Before this, the pet
/// carried a persisted `isPremium` field that the wardrobe accepted as proof of
/// purchase, so a restored backup could unlock paid content with no
/// transaction behind it. That field is now a display cache written *from*
/// this service and never read as a grant.
///
/// The offline case is handled by [EntitlementStore], which caches the store's
/// own last answer for [EntitlementStore.grace]. Without it, a paying customer
/// would meet the paywall again at every cold start that happened before the
/// billing client connected.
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

  /// True when AnimAi+ features are available: either the store says the
  /// product is owned, or the 21-day trial is still running.
  ///
  /// Kept separate from [isPremium] on purpose. `isPremium` is the store's
  /// answer and must stay that way — the privacy tests assert that a restored
  /// pet field cannot become a purchase. A trial is a different kind of
  /// permission: the app itself promises it for 21 days, so it belongs in an
  /// explicit second accessor rather than being folded into the store answer.
  static bool get hasAccess => _isPremium || _trialActive;
  static bool _trialActive = false;

  /// Test seam: sets the trial state without touching the filesystem.
  ///
  /// Only a test calls this. It is not a grant path — the trial flag it writes
  /// is the same one `initTrial` computes from the on-disk clock.
  @visibleForTesting
  static void debugSetTrial({required bool active, int daysLeft = 0}) {
    _trialActive = active;
    _trialDaysLeft = daysLeft;
  }

  /// Whole trial days left, for the paywall. Zero once owned or expired.
  static int get trialDaysLeft => _isPremium ? 0 : _trialDaysLeft;
  static int _trialDaysLeft = 0;

  static bool get isAvailable => _available;
  static List<ProductDetails> get products => _products;

  /// Where the current answer came from. `store` when billing answered in this
  /// session, `cache` when a previous answer is being honoured offline, `none`
  /// before either. Diagnostics reads it; nothing grants on it.
  static EntitlementSource get entitlementSource => _source;
  static EntitlementSource _source = EntitlementSource.none;

  /// The last time the store itself answered, if it ever did.
  static DateTime? get entitlementCheckedAt => _checkedAt;
  static DateTime? _checkedAt;

  static ProductDetails? productFor(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Sets up the trial only, before the first frame.
  ///
  /// Billing may take seconds to connect; the trial is a local file and must
  /// be known by the time a person opens the wardrobe, so it is read on its
  /// own ahead of `runApp`.
  static Future<void> initTrial() async {
    await TrialStore.ensureStarted();
    _trialActive = await TrialStore.isActive();
    _trialDaysLeft = await TrialStore.daysLeft();
  }

  static Future<void> init() async {
    // The trial is independent of store availability: a person offline, or on
    // a build where product ids have not been injected yet, still gets the
    // promised 21 days. It must therefore be set up before the early return.
    await initTrial();
    if (!ReleaseConfig.purchasesConfigured &&
        !ReleaseConfig.allowTestPurchases) {
      return;
    }
    // Honour the store's last answer before the billing client connects, so a
    // paying customer does not see the paywall during the first seconds of a
    // cold start, and so an offline launch does not silently demote them.
    final cached = await EntitlementStore.read();
    if (cached.premium) {
      _checkedAt = cached.at;
      _setPremium(true, source: EntitlementSource.cache);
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
        if (past.error == null) {
          // A lapsed subscription is still returned by the store for a while,
          // and `status` stays `purchased`; only the expiry in the signed
          // original JSON says whether it is still live. Without this read, a
          // cancelled monthly plan kept AnimAi+ forever.
          final owned = past.pastPurchases.any(
            (p) =>
                (p.productID == premiumId || p.productID == monthlyId) &&
                p.status == PurchaseStatus.purchased &&
                _stillLive(p),
          );
          for (final p in past.pastPurchases) {
            if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          }
          await _record(premium: owned);
          return;
        }
      } catch (error) {
        debugPrint('queryPastPurchases failed: $error');
      }
    }
    // Other platforms (or a failed query): restore, which can only grant.
    await _iap.restorePurchases();
  }

  /// Whether a store answer is still valid right now.
  ///
  /// A lifetime purchase has no expiry and is always live. A subscription
  /// carries `expiryTimeMillis` inside the signed `originalJson`; the Dart
  /// `PurchaseDetails` does not expose it, so the raw payload is parsed. When
  /// the field is missing or unreadable the purchase is trusted — refusing on
  /// a parse failure would take AnimAi+ away from a paying customer, which is
  /// the worse mistake.
  static bool _stillLive(PurchaseDetails p) {
    if (p.productID == premiumId) return true;
    final raw = p.verificationData.serverVerificationData;
    if (raw.isEmpty) return true;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return true;
      final expiry = decoded['expiryTimeMillis'];
      final millis = expiry is String
          ? int.tryParse(expiry)
          : expiry is int
              ? expiry
              : null;
      if (millis == null) return true;
      return DateTime.fromMillisecondsSinceEpoch(millis)
          .isAfter(DateTime.now());
    } catch (_) {
      return true;
    }
  }

  /// Records a store answer: sets the entitlement, its provenance, and the
  /// cache that stands in for the store when it cannot be reached.
  static Future<void> _record({required bool premium}) async {
    _checkedAt = DateTime.now();
    await EntitlementStore.write(premium: premium, at: _checkedAt!);
    _setPremium(premium, source: EntitlementSource.store);
  }

  /// Sets the entitlement. [source] is recorded, never inferred: an answer that
  /// came from the cache must not be reported as one that came from the store.
  static void _setPremium(bool value, {EntitlementSource? source}) {
    if (source != null) _source = source;
    if (_isPremium == value) return;
    _isPremium = value;
    _entitlement.add(value);
  }

  /// Records a store answer the way the billing plugin would.
  ///
  /// Tests need this because the real grant arrives on a platform channel that
  /// no unit test has. Feeding the pet's own grant stream instead would prove
  /// nothing about this class — that stream is downstream of it, so a test
  /// using it can pass while the authority is bypassed.
  @visibleForTesting
  static Future<void> debugRecordStoreAnswer({required bool premium}) =>
      _record(premium: premium);

  /// Returns the service to its pre-init state. Static state survives between
  /// tests in the same file, so a grant from one test would otherwise leak
  /// into the next and make it pass for the wrong reason.
  @visibleForTesting
  static void debugReset() {
    _isPremium = false;
    _trialActive = false;
    _trialDaysLeft = 0;
    _available = false;
    _products = const [];
    _source = EntitlementSource.none;
    _checkedAt = null;
    lastError.value = null;
    busy.value = false;
  }

  /// Test seam: makes the store reachable without a billing client.
  ///
  /// This is what lets a test exercise the two states that need no purchase:
  /// a store that answered but is selling nothing, and a store that answered
  /// with no plans in this version's track. It grants nothing — [isPremium]
  /// is untouched, and only [_record] may set that.
  @visibleForTesting
  static void debugSetAvailable({required bool available}) {
    _available = available;
  }

  static Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      final ours = p.productID == premiumId || p.productID == monthlyId;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          // Acknowledge before granting. `_record` used to run first, so a
          // purchase whose acknowledgement then failed kept AnimAi+ unlocked
          // with an unacknowledged transaction the store would refund within
          // three days -- an unlocked app followed by a silent revocation.
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          if (ours && _stillLive(p)) await _record(premium: true);
          lastError.value = null;
          busy.value = false;
        case PurchaseStatus.error:
          lastError.value = p.error?.message ?? 'Purchase failed';
          busy.value = false;
          // The store may have refused the transaction it had already
          // delivered; ask it what is actually owned rather than guessing.
          await refreshEntitlement();
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
        case PurchaseStatus.canceled:
          busy.value = false;
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
        case PurchaseStatus.pending:
          busy.value = true;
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

  static Future<void> restore() async {
    lastError.value = null;
    await refreshEntitlement();
  }

  static void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
