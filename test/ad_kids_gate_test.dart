import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/ad_service.dart';

void main() {
  setUp(() {
    AdService.setKidsMode(false);
    AdService.setPremium(false);
  });

  tearDown(() {
    AdService.setKidsMode(false);
    AdService.setPremium(false);
  });

  test('kids mode suppresses the loaded ad and every future offer', () async {
    AdService.setKidsMode(true);
    expect(AdService.adsSuppressed, isTrue);
    expect(AdService.rewardReady.value, isFalse);

    // With ads suppressed, SDK init must not run even when a unit id exists.
    await AdService.init();
    AdService.loadRewarded();
    expect(AdService.rewardReady.value, isFalse);

    var rewarded = false;
    AdService.showRewarded(onReward: () => rewarded = true);
    expect(rewarded, isFalse);
  });

  test('leaving kids mode does not resurrect an old ad', () {
    AdService.setKidsMode(true);
    AdService.setKidsMode(false);
    expect(AdService.adsSuppressed, isFalse);
    expect(AdService.rewardReady.value, isFalse);
  });

  test('the trial suppresses ads, because the listing says it does', () {
    // `setPremium` receives `PurchaseService.hasAccess` - premium OR the
    // 21-day trial. It used to receive `isPremium` on the wipe path and to be
    // driven straight off the store stream, so a trial user kept the rewarded
    // offer their copy promised was gone.
    AdService.setPremium(true);
    expect(AdService.adsSuppressed, isTrue);
  });

  test('kids mode and the trial are independent switches', () {
    // Ending the trial must not leave ads suppressed just because kids mode
    // was on at some point, and turning kids mode off must not unsuppress a
    // paid or trialing pet.
    AdService.setPremium(true);
    AdService.setKidsMode(true);
    AdService.setKidsMode(false);
    expect(AdService.adsSuppressed, isTrue);

    AdService.setPremium(false);
    expect(AdService.adsSuppressed, isFalse);
  });

  test('ads resume when the trial ends, not before', () {
    AdService.setPremium(true);
    expect(AdService.adsSuppressed, isTrue);
    // A pet with no purchase and an expired trial: hasAccess is false, so the
    // caller passes false and ads are allowed again.
    AdService.setPremium(false);
    expect(AdService.adsSuppressed, isFalse);
  });
}
