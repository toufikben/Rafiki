import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/premium/limit_sheet.dart';
import 'package:rafiq/features/premium/premium_screen.dart';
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
    test('a free user fits below the limit and not at it', () {
      // Used 0 of 1 companion: still fits. Used 1: at the limit.
      expect(
          PremiumLimits.fits(0, PremiumLimits.freeCompanions, unlocked: false),
          isTrue);
      expect(
          PremiumLimits.fits(1, PremiumLimits.freeCompanions, unlocked: false),
          isFalse);
    });

    test('many companions always fit once the tier is open', () {
      expect(
        PremiumLimits.fits(99, PremiumLimits.freeCompanions, unlocked: true),
        isTrue,
      );
    });

    test('the wardrobe split adds up to the real closet', () {
      // 4 free hats + 4 neck + 2 glasses + 5 beds + 5 collars = 20.
      expect(PremiumLimits.freeWardrobeItems, 20);
      // 1 crown + 1 sunglasses + 4 beds + 1 collar = 7.
      expect(PremiumLimits.premiumWardrobeItems, 7);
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
      // limits in the code. A paywall that sells something free is worse than
      // one that sells less.
      expect(find.textContaining('Unlimited open letters'), findsNothing);
      expect(find.textContaining('not thirty days'), findsNothing);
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
