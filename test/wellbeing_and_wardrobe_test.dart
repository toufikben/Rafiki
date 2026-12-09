// The wellbeing store and the wardrobe locks: two areas the file listing said
// had no test of their own, and both are the kind of code where a wrong number
// is silent.
//
// `habits_store` is what the weekly report, the calm screens and the step
// counter all write to, and its day keys are the thing every counter depends
// on. A counter that resets at the wrong moment is invisible in a screenshot
// and obvious to a user who lost their streak.
//
// `Unlock` is where "earned" and "paid for" meet: an item's `Unlock` says which
// stage or how many interactions open it, and `isOpen` takes the store's answer
// for the premium ones. The tests here pin both, including the documented
// bypass that was closed: a restored backup's `isPremium` field must never
// stand in for a real purchase.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/features/wardrobe/wardrobe_screen.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/services/premium_limits.dart';
import 'package:rafiq/wellbeing/habits_store.dart';

void main() {
  group('habits: day boundaries', () {
    late Directory dir;
    late DateTime now;

    HabitsStore build() => HabitsStore(
          clock: () => now,
          fileProvider: () async => File('${dir.path}/habits.json'),
        );

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('habits_gate');
      now = DateTime(2026, 12, 8, 9);
    });

    tearDown(() async {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('water is counted per day and the next morning starts empty',
        () async {
      final store = build();
      await store.drinkWater();
      await store.drinkWater();
      await store.drinkWater();
      expect(store.waterToday, 3);

      // Same calendar day, later clock: still 3.
      now = DateTime(2026, 12, 8, 23, 59);
      expect(store.waterToday, 3);

      // Next day: 0, without anything having to be reset explicitly.
      now = DateTime(2026, 12, 9, 0, 1);
      expect(store.waterToday, 0);
      await store.drinkWater();
      expect(store.waterToday, 1);
    });

    test('water survives a save and reload, and does not double-count',
        () async {
      final first = build();
      await first.drinkWater();
      await first.drinkWater();

      final second = build();
      await second.load();
      expect(second.waterToday, 2, reason: 'the file is the record of the day');
    });

    test('one mood per day, and the latest one wins', () async {
      final store = build();
      await store.logMood(2);
      expect(store.moodToday, 2);
      await store.logMood(4);
      expect(store.moodToday, 4,
          reason: 'a person who changes their mind is not two moods');
      expect(store.moods.where((m) => m.mood == 2).length, 0,
          reason: 'the earlier entry is replaced, not appended');
    });

    test('a mood outside 0..4 is clamped rather than stored', () async {
      final store = build();
      await store.logMood(99);
      expect(store.moodToday, 4);
      await store.logMood(-3);
      expect(store.moodToday, 0);
    });

    test('the week view is seven days, oldest first, gaps stay null', () async {
      final store = build();
      await store.logMood(3);
      // Jump forward three days: the week should show gaps and then the mood.
      now = DateTime(2026, 12, 11, 10);
      await store.logMood(4);

      final week = store.moodWeek();
      expect(week.length, 7);
      expect(week.last, 4, reason: 'today is the last entry');
      expect(week.where((m) => m == 3).length, 1,
          reason: 'the earlier mood is still in the window');
      expect(week.where((m) => m == null).length, 5,
          reason: 'days with no mood are gaps, not zeroes');
    });

    test('gratitude keeps the last 365 and ignores blank text', () async {
      final store = build();
      await store.addGratitude('  ');
      expect(store.gratitude, isEmpty, reason: 'whitespace is not a memory');

      for (var i = 0; i < 400; i++) {
        await store.addGratitude('thing $i');
      }
      expect(store.gratitude.length, 365);
      expect(store.gratitude.last.text, 'thing 399');
      expect(store.gratitude.first.text, 'thing 35',
          reason: 'the oldest were dropped, not the newest');
    });

    test('digUp prefers a memory that is not from today', () async {
      final store = build();
      await store.addGratitude('today only');
      // With a single memory from today, that is all there is to dig up.
      expect(store.digUp(0)?.text, 'today only');

      now = DateTime(2026, 12, 9, 9);
      await store.addGratitude('yesterday');
      now = DateTime(2026, 12, 10, 9);
      await store.addGratitude('today');

      // Two older memories and one from today: never today's when an older
      // one exists, whatever the seed.
      for (var seed = 0; seed < 8; seed++) {
        expect(store.digUp(seed)?.text, isNot('today'));
      }
    });

    test('a wipe forgets everything, including the counters', () async {
      final store = build();
      await store.drinkWater();
      await store.logMood(4);
      await store.addGratitude('something');
      await store.completeBreathing();
      await store.completeFocus();
      await store.setAlarm(420);
      await store.clear();

      expect(store.waterToday, 0);
      expect(store.moodToday, isNull);
      expect(store.gratitude, isEmpty);
      expect(store.stepsToday, 0);
      expect(store.breathingSessions, 0);
      expect(store.focusSessions, 0);
      expect(store.alarmMinutes, isNull);
    });
  });

  group('habits: walks from the step counter', () {
    late Directory dir;
    late DateTime now;

    HabitsStore build() => HabitsStore(
          clock: () => now,
          fileProvider: () async => File('${dir.path}/habits.json'),
        );

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('habits_steps');
      now = DateTime(2026, 12, 8, 9);
    });

    tearDown(() async {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('the first reading of a day is a baseline, not a walk', () async {
      final store = build();
      // The sensor reports steps since boot; the first number is meaningless
      // on its own and must not be credited.
      expect(await store.recordStepCounter(8000), 0);
      expect(store.walksToday, 0);
      expect(store.stepsToday, 0, reason: 'the baseline is not walked today');

      // 1000 more steps is one walk.
      expect(await store.recordStepCounter(9000), 1);
      expect(store.walksToday, 1);
      expect(store.stepsToday, 1000);
    });

    test('walks are credited once each, at 1000 steps apiece', () async {
      final store = build();
      await store.recordStepCounter(0);

      expect(await store.recordStepCounter(999), 0);
      expect(store.walksToday, 0);

      expect(await store.recordStepCounter(1000), 1);
      expect(store.walksToday, 1);

      // No new walk for the steps between 1000 and 1999.
      expect(await store.recordStepCounter(1500), 0);
      expect(store.walksToday, 1);

      expect(await store.recordStepCounter(2000), 1);
      expect(store.walksToday, 2);
    });

    test('a reboot mid-day keeps the steps already counted', () async {
      final store = build();
      await store.recordStepCounter(500);
      await store.recordStepCounter(1500);
      expect(store.walksToday, 1);
      expect(store.stepsToday, 1000);

      // The phone reboots: the counter restarts near zero. The reading is
      // lower than the last one, so it is counted as steps walked since the
      // reboot rather than being thrown away, and the walk already earned is
      // not revoked.
      expect(await store.recordStepCounter(300), 0);
      expect(store.walksToday, 1, reason: 'the reboot is not a new day');
      expect(store.stepsToday, 1300,
          reason: '1000 before the reboot, 300 of the new count');
    });

    test('walks are capped per day, and the cap resets tomorrow', () async {
      final store = build();
      await store.recordStepCounter(0);
      // 12 walks' worth of steps in one jump.
      await store.recordStepCounter(12 * HabitsStore.stepsPerWalk);
      expect(store.walksToday, HabitsStore.maxWalksPerDay);

      now = DateTime(2026, 12, 9, 8);
      expect(store.walksToday, 0);
      expect(store.stepsToday, 0);
      // The first reading of the new day is a baseline again.
      expect(await store.recordStepCounter(50000), 0);
      expect(await store.recordStepCounter(51000), 1);
    });

    test('a walk count survives a reload and is not double-credited', () async {
      final first = build();
      await first.recordStepCounter(0);
      await first.recordStepCounter(2000);
      expect(first.walksToday, 2);

      final second = build();
      await second.load();
      expect(second.walksToday, 2, reason: 'the file is the record of the day');
      expect(await second.recordStepCounter(2000), 0,
          reason: 'the same reading again is no new walking');
      expect(second.walksToday, 2);
    });
  });

  group('the wardrobe: what is earned, what is bought', () {
    /// A pet at a given stage with a given number of interactions.
    PetState petAt({
      int stage = 0,
      int interactions = 0,
      bool isPremium = false,
    }) {
      final pet = PetState()
        ..evolutionStage = stage
        ..totalInteractions = interactions
        ..isPremium = isPremium;
      return pet;
    }

    test('the free items are open on a brand-new pet', () {
      final pet = petAt();
      expect(Unlock.free.isOpen(pet, premiumUser: false), isTrue);
      expect(WardrobeItems.hats[DogHat.none]!.isOpen(pet, premiumUser: false),
          isTrue);
      expect(WardrobeItems.hats[DogHat.party]!.isOpen(pet, premiumUser: false),
          isTrue);
      expect(
        WardrobeItems.neck[DogNeckwear.bandana]!
            .isOpen(pet, premiumUser: false),
        isTrue,
      );
      expect(WardrobeItems.beds[DogBed.plaid]!.isOpen(pet, premiumUser: false),
          isTrue);
      expect(WardrobeItems.collars[0].isOpen(pet, premiumUser: false), isTrue);
    });

    test('an earned item needs its stage and its interactions', () {
      final flower = WardrobeItems.hats[DogHat.flower]!;
      expect(flower.interactions, 25);
      expect(flower.premium, isFalse, reason: 'earned, not sold');

      expect(
          flower.isOpen(petAt(interactions: 24), premiumUser: false), isFalse);
      expect(
          flower.isOpen(petAt(interactions: 25), premiumUser: false), isTrue);

      final donut = WardrobeItems.beds[DogBed.donut]!;
      expect(donut.stage, 1);
      expect(donut.isOpen(petAt(stage: 0), premiumUser: false), isFalse);
      expect(donut.isOpen(petAt(stage: 1), premiumUser: false), isTrue);
    });

    test('a premium item needs the store to say so, not the pet field', () {
      // The documented bypass: `PetState.isPremium` is a display cache written
      // from the store, and a restored backup can carry it with no transaction
      // behind it. `isOpen` must take the authority, so the field alone opens
      // nothing.
      final crown = WardrobeItems.hats[DogHat.crown]!;
      expect(crown.premium, isTrue);

      final richButNotPaid =
          petAt(stage: 9, interactions: 9999, isPremium: true);
      expect(
        crown.isOpen(richButNotPaid, premiumUser: false),
        isFalse,
        reason: 'the pet field is a cache, not proof of purchase',
      );
      expect(crown.isOpen(richButNotPaid, premiumUser: true), isTrue);
    });

    test('paying still needs the stage for an item that is also gated', () {
      // A purchase opens what is *sold*, not what is *earned*. Beds marked
      // premium today are premium-only, but the rule is asserted in the shape
      // it would break if one were both.
      const both = Unlock(stage: 2, premium: true);
      expect(both.isOpen(petAt(stage: 1), premiumUser: true), isFalse,
          reason: 'paying does not skip the growth stage');
      expect(both.isOpen(petAt(stage: 2), premiumUser: true), isTrue);
      expect(both.isOpen(petAt(stage: 2), premiumUser: false), isFalse);
    });

    test('the paywall numbers are the real tables, not a restatement', () {
      // The bug this catches: `freeWardrobeItems` was 20 while the tables held
      // 21, because `beanie` (120 interactions) was left out of the comment
      // that produced the number. It is earned rather than free on day one,
      // but it is not a purchase, so the free app contains it.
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
        reason: 'the paywall prints this number; it must be the real closet',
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

      // Every item is in exactly one of the two groups: no item is neither
      // free nor sold, and none is counted twice.
      final everything = WardrobeItems.hats.length +
          WardrobeItems.neck.length +
          WardrobeItems.glasses.length +
          WardrobeItems.beds.length +
          WardrobeItems.collars.length;
      expect(
        PremiumLimits.freeWardrobeItems + PremiumLimits.premiumWardrobeItems,
        everything,
      );
    });

    test('a tier that adds more than the free app has is not a tier', () {
      expect(
        PremiumLimits.premiumWardrobeItems,
        lessThan(PremiumLimits.freeWardrobeItems),
        reason: 'the paid addition is a bonus on top, not the whole closet',
      );
    });
  });
}
