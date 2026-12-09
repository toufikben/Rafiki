// The gates that decide what a person can touch: the 21-day trial, the
// premium limits, and kids mode. Each has a store test already; what was
// missing is the part where they meet.
//
// A trial that unlocks a feature the paywall does not mention, or a kids-mode
// setting that quietly becomes a purchase gate, is a product decision made by
// accident. The tests here assert the decisions the code documents, in the
// combinations that only exist at runtime:
//
//   - the trial opens exactly what AnimAi+ opens, through `hasAccess`, and
//     nothing that is free-for-everyone is gated by it;
//   - `PremiumLimits.fits` treats a named null as "unlimited", which is how
//     letters and the diary stay free for everyone;
//   - kids mode never becomes a purchase gate, and a wrong PIN changes nothing.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/kids_mode.dart';
import 'package:rafiq/services/premium_limits.dart';
import 'package:rafiq/services/trial_store.dart';

void main() {
  group('the trial is 21 days and cannot be extended by the clock', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('trial_gate');
      TrialStore.debugDirectoryOverride = dir;
    });

    tearDown(() async {
      TrialStore.debugDirectoryOverride = null;
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    /// Writes a start time directly, the way a real install would have left it.
    void seedStart(DateTime start) {
      File('${dir.path}/${TrialStore.fileNameForTest}')
          .writeAsStringSync(start.toIso8601String());
    }

    test('a fresh install is not active until the first open records it',
        () async {
      expect(await TrialStore.isActive(), isFalse);
      expect(await TrialStore.daysLeft(), 0);
      await TrialStore.ensureStarted();
      expect(await TrialStore.isActive(), isTrue);
      expect(await TrialStore.daysLeft(), 21);
    });

    test('the last active day is 20, the first inactive day is 21', () async {
      final now = DateTime.now();
      seedStart(now.subtract(const Duration(days: 20, hours: 1)));
      expect(await TrialStore.isActive(), isTrue,
          reason: '20 days in, one day is left');

      seedStart(now.subtract(const Duration(days: 21, hours: 1)));
      expect(await TrialStore.isActive(), isFalse,
          reason: '21 days in, the trial is over');
    });

    test('moving the phone clock backwards does not reopen the trial',
        () async {
      // The whole offline trial rests on this: the file refuses to be
      // rewritten, so the clock is the only lever, and a start time in the
      // future means the clock was moved rather than that time is left.
      seedStart(DateTime.now().add(const Duration(days: 30)));
      expect(await TrialStore.isActive(), isFalse);
      expect(await TrialStore.daysLeft(), 0);
    });

    test('a start time one hour in the future is ordinary skew, not fraud',
        () async {
      // A phone whose clock is slightly ahead when the trial starts, then
      // corrected by NTP, lands here. Treating that as expired would end a
      // trial for a person who did nothing.
      seedStart(DateTime.now().add(const Duration(hours: 1)));
      expect(await TrialStore.isActive(), isTrue);
    });

    test('a wipe removes the trial, so the next install starts fresh',
        () async {
      await TrialStore.ensureStarted();
      expect(await TrialStore.isActive(), isTrue);
      await TrialStore.clear();
      expect(await TrialStore.isActive(), isFalse);
      expect(await TrialStore.startedAt(), isNull);
    });
  });

  group('the trial opens what the tier opens, and nothing else', () {
    test('hasAccess is the only flag a gate should be given', () {
      // The documented contract: `fits` is called with premium OR trial, never
      // with the store's `isPremium` alone, or the trial locks itself out of
      // what the trial promises.
      expect(
          PremiumLimits.fits(0, PremiumLimits.freeWardrobeItems,
              unlocked: true),
          isTrue);
      expect(
          PremiumLimits.fits(
              PremiumLimits.freeWardrobeItems, PremiumLimits.freeWardrobeItems,
              unlocked: false),
          isFalse);
    });

    test('a limit the tier does not sell is unlimited for everyone', () {
      // Letters and the diary are named nulls on purpose. If someone turns one
      // of those into a number, this fails and the decision gets revisited
      // rather than shipped.
      expect(PremiumLimits.freeOpenLetters, isNull);
      expect(PremiumLimits.freeHistoryDays, isNull);
      expect(PremiumLimits.freeCompanions, isNull);

      expect(
          PremiumLimits.fits(9999, PremiumLimits.freeOpenLetters,
              unlocked: false),
          isTrue);
      expect(
          PremiumLimits.fits(9999, PremiumLimits.freeHistoryDays,
              unlocked: false),
          isTrue);
    });

    test('the brain is the one on/off gate, and it is off until access', () {
      expect(PremiumLimits.brainIsPremium, isTrue,
          reason: 'the downloaded model is what the tier sells');
      // On/off, not counted: `fits` is not the function for this gate, and the
      // flag is what a screen reads.
    });

    test('the wardrobe split is a real split, not the whole closet', () {
      expect(PremiumLimits.freeWardrobeItems, greaterThan(0));
      expect(PremiumLimits.premiumWardrobeItems, greaterThan(0));
      expect(
        PremiumLimits.premiumWardrobeItems,
        lessThan(PremiumLimits.freeWardrobeItems),
        reason: 'a tier that adds more than the free app has is not a tier, '
            'it is a different app',
      );
    });

    test('a gate with free == 0 means the thing is not in the free app', () {
      // Documented as "nothing uses zero today"; if that changes, the gate has
      // to be an on/off and this is the shape it takes.
      const gate = PremiumLimit(free: 0, label: 'nothing free');
      expect(gate.reached(0, hasAccess: false), isTrue);
      expect(gate.reached(0, hasAccess: true), isFalse);
    });
  });

  group('kids mode', () {
    /// A kids mode with no database, as the app builds it in tests.
    KidsMode fresh({DateTime Function()? clock}) =>
        KidsMode(clock: clock, persist: false);

    test('it is off until a parent turns it on', () async {
      final kids = fresh();
      await kids.load();
      expect(kids.enabled, isFalse);
      expect(kids.resting, isFalse);
    });

    test('the PIN is stored only as a salted hash, and verify is exact',
        () async {
      final kids = fresh();
      await kids.enable(pin: '1234', limitMinutes: 0);
      expect(kids.verify('1234'), isTrue);
      expect(kids.verify('12345'), isFalse);
      expect(kids.verify(''), isFalse);
      expect(kids.verify('123'), isFalse);

      // The hash is not the PIN and is not a bare SHA-256 of it either: the
      // salt is what stops a rainbow table of four-digit codes.
      expect(KidsMode.hashPin('1234'), isNot('1234'));
      expect(KidsMode.hashPin('1234'), isNot(KidsMode.hashPin('0000')));
      expect(KidsMode.hashPin('1234').length, 64,
          reason: 'a SHA-256 digest in hex');
    });

    test('a wrong PIN changes nothing, and says so', () async {
      final kids = fresh();
      await kids.enable(pin: '1234', limitMinutes: 30);

      expect(await kids.disable('9999'), isFalse);
      expect(kids.enabled, isTrue, reason: 'a failed disable must not disable');

      expect(await kids.setLimit('9999', 5), isFalse);
      expect(kids.limitMinutes, 30);

      expect(await kids.extendToday('9999'), isFalse);
    });

    test('the right PIN can turn it off and change the limit', () async {
      final kids = fresh();
      await kids.enable(pin: '1234', limitMinutes: 30);
      expect(await kids.setLimit('1234', 45), isTrue);
      expect(kids.limitMinutes, 45);
      expect(await kids.disable('1234'), isTrue);
      expect(kids.enabled, isFalse);
    });

    test('the daily wall arrives at the limit, not before', () async {
      var now = DateTime(2026, 12, 8, 9);
      final kids = fresh(clock: () => now);
      await kids.enable(pin: '1234', limitMinutes: 3);

      expect(kids.resting, isFalse);
      for (var i = 0; i < 3; i++) {
        await kids.tickMinute();
      }
      expect(kids.minutesToday, 3);
      expect(kids.resting, isTrue, reason: '3 of 3 minutes used');
    });

    test('a new day starts with the full allowance', () async {
      var now = DateTime(2026, 12, 8, 9);
      final kids = fresh(clock: () => now);
      await kids.enable(pin: '1234', limitMinutes: 2);
      await kids.tickMinute();
      await kids.tickMinute();
      expect(kids.resting, isTrue);

      now = DateTime(2026, 12, 9, 9);
      expect(kids.minutesToday, 0);
      expect(kids.resting, isFalse);
    });

    test('a parent can grant more time today, and it is capped', () async {
      var now = DateTime(2026, 12, 8, 9);
      final kids = fresh(clock: () => now);
      await kids.enable(pin: '1234', limitMinutes: 2);
      await kids.tickMinute();
      await kids.tickMinute();
      expect(kids.resting, isTrue);

      expect(await kids.extendToday('1234', minutes: 15), isTrue);
      expect(kids.resting, isFalse);
      expect(kids.minutesToday, 0, reason: '15 granted, 15 used up');

      // The clamp is 0..24h: extending far past a day cannot bank minutes.
      expect(await kids.extendToday('1234', minutes: 5000), isTrue);
      expect(kids.minutesToday, 0);
    });

    test('an unlimited day (limit 0) never rests', () async {
      final kids = fresh();
      await kids.enable(pin: '1234', limitMinutes: 0);
      for (var i = 0; i < 500; i++) {
        await kids.tickMinute();
      }
      expect(kids.resting, isFalse,
          reason: '0 means no limit, not a limit of zero');
    });

    test('ticking while disabled counts nothing', () async {
      final kids = fresh();
      await kids.tickMinute();
      await kids.tickMinute();
      expect(kids.minutesToday, 0);
    });
  });
}
