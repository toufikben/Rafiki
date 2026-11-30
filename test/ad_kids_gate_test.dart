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
}
