import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/premium/premium_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';
import 'package:rafiq/services/purchase_service.dart';

/// `M-01`: a trial user must see the trial on the paywall, not a wall that
/// pretends nothing is open. A purchased user must not see a countdown.
void main() {
  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PremiumScreen(),
      ),
    );
    await tester.pump();
  }

  tearDown(PurchaseService.debugReset);

  testWidgets('a running trial is shown with the days left', (tester) async {
    PurchaseService.debugSetTrial(active: true, daysLeft: 14);
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.trialTitle), findsOneWidget);
    expect(find.text(l10n.trialRemaining(14)), findsOneWidget);
    expect(find.text(l10n.trialBody), findsOneWidget);
  });

  testWidgets('what stays free is stated on the paywall', (tester) async {
    PurchaseService.debugSetTrial(active: true, daysLeft: 3);
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.premiumFreeForever), findsOneWidget);
    expect(find.text(l10n.premiumNoAds), findsOneWidget);
  });

  testWidgets('an expired trial shows no countdown', (tester) async {
    PurchaseService.debugSetTrial(active: false, daysLeft: 0);
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.trialTitle), findsNothing);
  });
}
