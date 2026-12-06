import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/release_config.dart';

/// Optional, user-initiated advertising.
///
/// The app never interrupts care with an interstitial. The only ad format is
/// a rewarded ad the user chooses to watch for a treat. Before any request the
/// Google UMP consent flow runs (GDPR/UK), and every request is configured as
/// family-safe: a virtual pet attracts children whatever the store listing
/// says, so content is capped at rating G and ads are non-personalised.
class AdService {
  static const String _testAndroidRewarded =
      'ca-app-pub-3940256099942544/5224354917';

  static RewardedAd? _rewarded;
  static bool _paidOrTrial = false;
  static bool _kidsMode = false;
  static bool _initialized = false;
  static bool _canRequestAds = false;
  static bool _loading = false;

  /// True when a rewarded ad is loaded and can be offered.
  static final ValueNotifier<bool> rewardReady = ValueNotifier<bool>(false);

  /// True while a premium entitlement or an active trial holds. Kept for
  /// source compatibility; new code should read [adsSuppressed] or the
  /// `PurchaseService` answer directly rather than this name.
  static bool get isPremium => _paidOrTrial;

  /// Ads are suppressed for a paying pet, for the 21-day trial, and always in
  /// kids mode. Kids mode is a promise in the store listing and privacy policy:
  /// a child must never see a rewarded-ad offer, even by accident.
  ///
  /// [setPremium] takes `PurchaseService.hasAccess`, not `isPremium`, because
  /// the listing sells the trial as "no ads" for its 21 days. Before this was
  /// named for what it receives, the two disagreed: `main.dart` skipped ad init
  /// while `hasAccess` was true, but this getter only knew about a real
  /// purchase. The app was therefore correct by accident on the cold-start path
  /// and would have shown ads to a trial user the moment init was called
  /// anywhere else.
  static bool get adsSuppressed => _paidOrTrial || _kidsMode;

  /// [value] is `PurchaseService.hasAccess` - premium **or** trial.
  static void setPremium(bool value) {
    _paidOrTrial = value;
    if (adsSuppressed) _clearAd();
  }

  static void setKidsMode(bool value) {
    _kidsMode = value;
    if (adsSuppressed) _clearAd();
  }

  static void _clearAd() {
    _rewarded?.dispose();
    _rewarded = null;
    rewardReady.value = false;
  }

  static bool get _configured =>
      ReleaseConfig.adsConfigured || ReleaseConfig.allowTestAds;

  static String get _unitId => ReleaseConfig.adsConfigured
      ? ReleaseConfig.adUnitId
      : _testAndroidRewarded;

  /// Runs consent, then the SDK. Safe to call more than once.
  static Future<void> init() async {
    if (_initialized || !_configured || adsSuppressed) return;
    _initialized = true;
    _canRequestAds = await _gatherConsent();
    if (!_canRequestAds) return;
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(
        maxAdContentRating: MaxAdContentRating.g,
        tagForChildDirectedTreatment: TagForChildDirectedTreatment.unspecified,
        tagForUnderAgeOfConsent: TagForUnderAgeOfConsent.unspecified,
      ),
    );
    await MobileAds.instance.initialize();
    loadRewarded();
  }

  static Future<bool> _gatherConsent() async {
    final done = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((error) {
            if (error != null) debugPrint('Consent form: ${error.message}');
          });
        } catch (error) {
          debugPrint('Consent form failed: $error');
        }
        if (!done.isCompleted) {
          done.complete(await ConsentInformation.instance.canRequestAds());
        }
      },
      (error) async {
        debugPrint('Consent update failed: ${error.message}');
        // A previous session's consent still counts.
        if (!done.isCompleted) {
          done.complete(await ConsentInformation.instance.canRequestAds());
        }
      },
    );
    return done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => false,
    );
  }

  static void loadRewarded() {
    if (adsSuppressed || !_canRequestAds || _loading || _rewarded != null) {
      return;
    }
    _loading = true;
    RewardedAd.load(
      adUnitId: _unitId,
      request: const AdRequest(nonPersonalizedAds: true),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          _rewarded = ad;
          rewardReady.value = true;
        },
        onAdFailedToLoad: (_) {
          _loading = false;
          _rewarded = null;
          rewardReady.value = false;
        },
      ),
    );
  }

  /// Shows the rewarded ad. [onReward] runs only if the user watched it.
  static void showRewarded({required VoidCallback onReward}) {
    if (adsSuppressed) return;
    final ad = _rewarded;
    if (ad == null) return;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewarded = null;
        rewardReady.value = false;
        loadRewarded();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        _rewarded = null;
        rewardReady.value = false;
      },
    );
    ad.show(onUserEarnedReward: (_, __) => onReward());
  }
}
