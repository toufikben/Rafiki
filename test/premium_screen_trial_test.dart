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

  testWidgets('a store with no plan on sale says so instead of showing a gap',
      (tester) async {
    // This is the shipped state of the release build until the two in-app
    // products exist in Play Console: billing connects, and both product ids
    // come back empty. An empty price list with no sentence around it reads
    // as a broken screen, so the paywall must say what is happening.
    PurchaseService.debugSetTrial(active: true, daysLeft: 21);
    PurchaseService.debugSetAvailable(available: true);
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    // The trial card sits above the price list, so the sentence is below the
    // fold on the test surface; a lazy ListView does not build it until asked.
    await tester.scrollUntilVisible(
      find.text(l10n.premiumNoProducts),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(l10n.premiumNoProducts), findsOneWidget);
    // It must not claim the store is down: the store answered.
    expect(find.text(l10n.premiumUnavailable), findsNothing);
  });

  testWidgets('an unreachable store keeps its own wording', (tester) async {
    PurchaseService.debugSetTrial(active: false, daysLeft: 0);
    await boot(tester);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.premiumUnavailable), findsOneWidget);
    expect(find.text(l10n.premiumNoProducts), findsNothing);
  });
}
