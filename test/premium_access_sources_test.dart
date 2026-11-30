import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `M-01` regression guard: the trial must actually reach every surface that
/// AnimAi+ unlocks. A future edit that goes back to `isPremium` in one of these
/// call sites would silently close a feature a trial user was promised, and no
/// widget test would notice because the surfaces are reached through several
/// screens.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('ads stay off while the trial is running', () {
    final main = read('lib/main.dart');
    expect(main, contains('PurchaseService.hasAccess'));
    expect(main,
        isNot(contains('if (!PurchaseService.isPremium) await AdService')));
  });

  test('the golden treat opens during the trial', () {
    final home = read('lib/features/home/home_screen.dart');
    expect(home, contains('if (PurchaseService.hasAccess)'));
    expect(home, contains('premiumAvailable: PurchaseService.hasAccess'));
  });

  test('premium wardrobe items open during the trial', () {
    final wardrobe = read('lib/features/wardrobe/wardrobe_screen.dart');
    expect(wardrobe, contains('premiumUser: PurchaseService.hasAccess'));
    expect(wardrobe, isNot(contains('premiumUser: PurchaseService.isPremium')));
  });

  test('isPremium stays the store answer only', () {
    final service = read('lib/services/purchase_service.dart');
    // The accessor must be a second getter, never a rewrite of isPremium.
    expect(service, contains('static bool get isPremium => _isPremium;'));
    expect(service,
        contains('static bool get hasAccess => _isPremium || _trialActive;'));
  });
}
