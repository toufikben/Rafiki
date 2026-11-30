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
  static bool _isPremium = false;
  static bool _kidsMode = false;
  static bool _initialized = false;
  static bool _canRequestAds = false;
  static bool _loading = false;

  /// True when a rewarded ad is loaded and can be offered.
  static final ValueNotifier<bool> rewardReady = ValueNotifier<bool>(false);

  static bool get isPremium => _isPremium;

  /// Ads are suppressed for a paying/user-on-trial pet and always in kids
  /// mode. Kids mode is a promise in the store listing and privacy policy:
  /// a child must never see a rewarded-ad offer, even by accident.
  static bool get adsSuppressed => _isPremium || _kidsMode;

  static void setPremium(bool value) {
    _isPremium = value;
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
