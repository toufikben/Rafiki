import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/premium/limit_sheet.dart';
import 'package:rafiq/features/premium/premium_screen.dart';
import 'package:rafiq/features/wardrobe/wardrobe_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';
import 'package:rafiq/services/premium_limits.dart';

Widget _wrap(Widget child) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );

void main() {
  group('PremiumLimits', () {
    test('a non-paying user at the limit does not fit', () {
      expect(PremiumLimits.fits(0, 20, unlocked: false), isTrue);
      expect(PremiumLimits.fits(19, 20, unlocked: false), isTrue);
      expect(PremiumLimits.fits(20, 20, unlocked: false), isFalse);
    });

    test('a limit the tier does not sell is unlimited for everyone', () {
      // Null means "no number", not "zero". Someone on their tenth companion
      // still fits, because a companion count is not one of the limits.
      expect(PremiumLimits.fits(99, null, unlocked: false), isTrue);
    });

    test('nothing is held back once the tier is open', () {
      expect(PremiumLimits.fits(999, 20, unlocked: true), isTrue);
    });

    test('the wardrobe split adds up to the real closet', () {
      // Derived from the actual tables rather than restated. The hardcoded
      // version of this test pinned 20 and passed, while the tables said 21:
      // `beanie` costs 120 interactions, so it is earned rather than free on
      // day one, but it is not a purchase and the paywall counts it as part
      // of the free app. A restated total cannot notice a new item; this can.
      final freeHats =
          WardrobeItems.hats.values.where((u) => !u.premium).length;
      final freeNeck =
          WardrobeItems.neck.values.where((u) => !u.premium).length;
      final freeGlasses =
          WardrobeItems.glasses.values.where((u) => !u.premium).length;
      final freeBeds =
          WardrobeItems.beds.values.where((u) => !u.premium).length;
      final freeCollars = WardrobeItems.collars.where((u) => !u.premium).length;

      expect(
        PremiumLimits.freeWardrobeItems,
        freeHats + freeNeck + freeGlasses + freeBeds + freeCollars,
        reason: 'the paywall quotes this number; it must be what the closet '
            'actually holds',
      );

      final paidHats = WardrobeItems.hats.values.where((u) => u.premium).length;
      final paidNeck = WardrobeItems.neck.values.where((u) => u.premium).length;
      final paidGlasses =
          WardrobeItems.glasses.values.where((u) => u.premium).length;
      final paidBeds = WardrobeItems.beds.values.where((u) => u.premium).length;
      final paidCollars = WardrobeItems.collars.where((u) => u.premium).length;

      expect(
        PremiumLimits.premiumWardrobeItems,
        paidHats + paidNeck + paidGlasses + paidBeds + paidCollars,
        reason: 'the AnimAi+ line on the paywall',
      );

      // And the numbers themselves, so a table edit that keeps the two
      // constants in step is still visible in the diff of this test.
      expect(PremiumLimits.freeWardrobeItems, 21);
      expect(PremiumLimits.premiumWardrobeItems, 7);
    });

    test('no companion line, because no second companion exists', () {
      // `petProvider` holds one `PetState`; there is no screen that adds a
      // second animal. Selling "more than one companion" would be the same
      // mistake the letters line made.
      expect(PremiumLimits.freeCompanions, isNull);
    });

    test('letters and the diary are not limits at all', () {
      // Named zeroes, not omissions: the tier does not sell someone their own
      // words back, and a null here is the record of that decision.
      expect(PremiumLimits.freeOpenLetters, isNull);
      expect(PremiumLimits.freeHistoryDays, isNull);
    });

    test('PremiumLimit.reached is false while the trial is open', () {
      const limit = PremiumLimit(free: 3, label: 'three');
      expect(limit.reached(3, hasAccess: true), isFalse);
      expect(limit.reached(3, hasAccess: false), isTrue);
      expect(limit.reached(2, hasAccess: false), isFalse);
    });
  });

  group('the paywall page', () {
    testWidgets('says what is never behind the tier', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(const PremiumScreen()));
      await tester.pump();

      expect(find.text('What AnimAi+ adds'), findsOneWidget);
      // The sentence that stops a reader assuming the worst about everything
      // that is not listed.
      expect(
        find.textContaining('Never behind this'),
        findsOneWidget,
      );
    });

    testWidgets('lists no feature it does not actually sell', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(const PremiumScreen()));
      await tester.pump();

      // Letters and history were on an early draft of this page and are not
      // limits in the code. So was "more than one companion": `petProvider`
      // holds a single pet, so no second one can be added. A paywall that sells
      // something free or something absent is worse than one that sells less.
      expect(find.textContaining('Unlimited open letters'), findsNothing);
      expect(find.textContaining('not thirty days'), findsNothing);
      expect(find.textContaining('More than one companion'), findsNothing);
    });
  });

  group('the gate dialog', () {
    testWidgets('names the feature and puts "not now" first', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    showPremiumLimitSheet(context, feature: 'The wardrobe'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('That needs AnimAi+'), findsOneWidget);
      expect(
        find.textContaining('The wardrobe'),
        findsOneWidget,
      );
      // The reassurance is in the dialog, not only on the paywall: the person
      // reaching a limit deserves to know nothing was taken away.
      expect(find.textContaining('stays exactly as it is'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      expect(find.text('See the plans'), findsOneWidget);
    });

    testWidgets('closing with "not now" opens nothing', (tester) async {
      var pushed = false;
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  final wants = await showPremiumLimitSheet(
                    context,
                    feature: 'The wardrobe',
                  );
                  pushed = wants;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Not now'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(pushed, isFalse);
      expect(find.text('That needs AnimAi+'), findsNothing);
    });
  });
}
