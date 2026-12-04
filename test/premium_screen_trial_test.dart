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
    // The paywall names the one thing the tier adds about ads, and then says
    // outright what is never behind it. The earlier draft of this test checked
    // three separate positive lines that no longer exist; the sentence that
    // matters is the reassurance, so that is what is asserted now.
    expect(find.text(l10n.premiumLimitAds), findsOneWidget);
    expect(find.text(l10n.premiumNeverLocked), findsOneWidget);
  });

  testWidgets('an expired trial shows no countdown', (tester) async {
    PurchaseService.debugSetTrial(active: false, daysLeft: 0);
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.trialTitle), findsNothing);
  });
}
