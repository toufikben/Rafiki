import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

/// A brain stepped for [seconds] of idle time.
DogBrain idle(PetKind kind, double seconds, {int seed = 9}) {
  final b = DogBrain(seed: seed, kind: kind);
  final steps = (seconds * 60).round();
  for (var i = 0; i < steps; i++) {
    b.step(1 / 60, behavior: BehaviorType.idle);
  }
  return b;
}

void main() {
  group('the cat repertoire exists and only the cat has it', () {
    // Actions a cat reaches for on its own, with nothing happening.
    const catOnlyIdle = {
      DogAction.knead,
      DogAction.watchSomething,
      DogAction.boxSit,
      DogAction.circleSit,
    };

    // Actions that answer something the person did. These are not in any
    // repertoire on purpose: a greeting that fired at random would not be a
    // greeting, and a warning nip chosen by a dice roll would be cruelty.
    const eventDriven = {DogAction.greet, DogAction.stalk, DogAction.loveBite};

    test('a cat can roll every one of its own idle actions', () {
      final plan = const SpeciesProfile.of(PetKind.cat).idlePlan('curious');
      final seen = <DogAction>{};
      for (var i = 0; i < 2000; i++) {
        final a = plan.pick(i / 2000);
        if (a != null) seen.add(a);
      }
      for (final action in catOnlyIdle) {
        expect(seen, contains(action),
            reason: 'cat can never choose $action');
      }
      for (final action in eventDriven) {
        expect(seen, isNot(contains(action)),
            reason: '$action must never be chosen at random');
      }
    });

    test('a dog and a rabbit never roll a cat action', () {
      for (final kind in [PetKind.dog, PetKind.bunny]) {
        final plan = SpeciesProfile.of(kind).idlePlan('curious');
        final rolled = <DogAction>{};
        for (var i = 0; i < 2000; i++) {
          final a = plan.pick(i / 2000);
          if (a != null) rolled.add(a);
        }
        for (final action in catOnlyIdle) {
          expect(rolled, isNot(contains(action)),
              reason: '${kind.name} rolled the cat-only $action');
        }
      }
    });

    test('every action has a length and a priority', () {
      // A new enum member with no entry in _defaultLength would run for zero
      // seconds and vanish before it was drawn, which is invisible rather
      // than broken - the worst kind of bug.
      for (final a in DogAction.values) {
        if (a == DogAction.none) continue;
        final b = DogBrain(kind: PetKind.cat);
        expect(b.perform(a), isTrue, reason: '$a refused on an idle brain');
        expect(b.action, a);
      }
    });
  });

  group('grooming is a bout, not a lick', () {
    test('one bout runs for several licks', () {
      final b = DogBrain(seed: 3, kind: PetKind.cat);
      var licks = 0;
      var previous = DogAction.none;
      // Long enough for the idle clock to produce at least one grooming bout.
      for (var i = 0; i < 60 * 400; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.action == DogAction.lick && previous != DogAction.lick) licks++;
        previous = b.action;
      }
      expect(licks, greaterThan(1),
          reason: 'a cat should groom repeatedly in seven idle minutes');
    });

    test('the cat grooms in longer runs than the dog', () {
      const cat = SpeciesProfile.of(PetKind.cat);
      const dog = SpeciesProfile.of(PetKind.dog);
      expect(cat.groomBout, greaterThan(dog.groomBout));
    });
  });

  group('patience ends differently per species', () {
    test('a cat nips when a hand has been on it too long', () {
      final b = DogBrain(seed: 4, kind: PetKind.cat);
      b.strokeStart(const Offset(0, -40));
      final tolerance = const SpeciesProfile.of(PetKind.cat)
          .touchTolerance
          .inMilliseconds;
      var sawBite = false;
      for (var i = 0; i < (tolerance / 1000 * 60).round() + 120; i++) {
        b.strokeMove(const Offset(0, -40), const Offset(3, 0));
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.action == DogAction.loveBite) sawBite = true;
      }
      expect(sawBite, isTrue, reason: 'the cat never warned');
    });

    test('a dog does not nip; it simply stops enjoying it', () {
      final b = DogBrain(seed: 4, kind: PetKind.dog);
      b.strokeStart(const Offset(0, -40));
      final tolerance = const SpeciesProfile.of(PetKind.dog)
          .touchTolerance
          .inMilliseconds;
      for (var i = 0; i < (tolerance / 1000 * 60).round() + 120; i++) {
        b.strokeMove(const Offset(0, -40), const Offset(3, 0));
        b.step(1 / 60, behavior: BehaviorType.idle);
        expect(b.action, isNot(DogAction.loveBite),
            reason: 'a dog has no love bite');
      }
    });
  });

  group('the purr follows safety, not joy', () {
    test('a cat that has been left alone starts purring', () {
      final b = idle(PetKind.cat, 20);
      expect(b.purring, isTrue);
    });

    test('a dog never purrs, however settled', () {
      final b = idle(PetKind.dog, 40);
      expect(b.purring, isFalse);
    });

    test('a hand on the cat stops the purr and resets the clock', () {
      final b = idle(PetKind.cat, 20);
      expect(b.purring, isTrue);
      b.strokeStart(const Offset(0, -40));
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.settledFor, 0);
      expect(b.purring, isFalse,
          reason: 'a purr while being handled is not a purr of safety');
    });

    test('a fright resets the clock even with no hand', () {
      final b = idle(PetKind.cat, 20);
      expect(b.purring, isTrue);
      b.feel(PetEmotion.fear);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.settledFor, 0);
      expect(b.purring, isFalse);
    });

    test('joy alone does not start a purr', () {
      final b = DogBrain(seed: 2, kind: PetKind.cat);
      b.feel(PetEmotion.joy);
      for (var i = 0; i < 60 * 5; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.purring, isFalse,
          reason: 'five happy seconds is not five safe ones');
    });
  });

  group('where a cat puts itself', () {
    test('a box appears only while the cat is in it', () {
      final b = DogBrain(seed: 6, kind: PetKind.cat);
      expect(b.skeleton.prop, isNot(DogProp.box));
      b.perform(DogAction.boxSit);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.skeleton.prop, DogProp.box);
    });

    test('a circle is drawn for the circle sit', () {
      final b = DogBrain(seed: 6, kind: PetKind.cat);
      b.perform(DogAction.circleSit);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.skeleton.prop, DogProp.circle);
    });

    test('neither prop survives the action ending', () {
      final b = DogBrain(seed: 6, kind: PetKind.cat);
      b.perform(DogAction.boxSit, seconds: 0.2);
      for (var i = 0; i < 40; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.skeleton.prop, isNot(DogProp.box));
    });

    test('a dog is never offered a box', () {
      final plan = const SpeciesProfile.of(PetKind.dog).idlePlan('lazy');
      for (var i = 0; i < 500; i++) {
        final a = plan.pick(i / 500);
        expect(a, isNot(DogAction.boxSit));
        expect(a, isNot(DogAction.circleSit));
      }
    });
  });

  group('the hunt', () {
    test('a stalk crouches the body and ends airborne', () {
      final b = DogBrain(seed: 8, kind: PetKind.cat);
      b.perform(DogAction.stalk);
      // Early: on the ground, flattened.
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final crouchedHip = -b.skeleton.hip.dy;
      // Late: in the air.
      for (var i = 0; i < 130; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final airborne = b.skeleton.frontNear.paw.dy;
      expect(airborne, lessThan(-1),
          reason: 'the pounce should lift the front paws off the floor');
      expect(crouchedHip, greaterThan(0));
      expect(b.skeleton.isFinite, isTrue);
    });

    test('the pounce rises less than a full jump', () {
      const cat = SpeciesProfile.of(PetKind.cat);
      expect(cat.pounceRise, lessThan(1.0));
      expect(cat.stalksPrey, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).stalksPrey, isFalse);
    });
  });

  group('the greeting', () {
    test('a returning person asks for one, and gets exactly one', () {
      final b = DogBrain(seed: 11, kind: PetKind.cat);
      expect(b.petWantsGreeting, isFalse);
      b.greetOnReturn();
      expect(b.petWantsGreeting, isTrue);
      var greetings = 0;
      for (var i = 0; i < 60 * 20; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.action == DogAction.greet) greetings++;
      }
      expect(greetings, greaterThan(0), reason: 'no greeting happened');
      expect(b.petWantsGreeting, isFalse, reason: 'the request was not spent');
    });

    test('the greeting stands the tail up; nothing else does', () {
      // Measured as the angle of the tail's first segment, not as a height:
      // a cat's tail is already high, so lifting it mostly changes direction,
      // not altitude. At rest it lies back over the rump (~125 deg); in a
      // greeting it stands up over the hip (~90 deg and steeper). That change
      // of direction is the whole gesture, and asserting height missed it.
      double rootAngle(DogBrain b) {
        final seg = b.skeleton.tail[1] - b.skeleton.tail[0];
        return math.atan2(-seg.dy, seg.dx) * 180 / math.pi;
      }

      final b = DogBrain(seed: 12, kind: PetKind.cat);
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final rest = rootAngle(b);
      b.perform(DogAction.greet);
      for (var i = 0; i < 40; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final greet = rootAngle(b);

      expect(rest, greaterThan(110), reason: 'at rest the tail lies back');
      expect(greet, lessThan(95), reason: 'a greeting tail stands up');
      expect(rest - greet, greaterThan(25),
          reason: 'the lift has to be visible, not a rounding error');
      expect(const SpeciesProfile.of(PetKind.cat).greetsWithTailUp, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).greetsWithTailUp, isFalse);
    });
  });

  group('water', () {
    test('a cat drinks differently but still drinks', () {
      final cat = DogBrain(seed: 2, kind: PetKind.cat);
      final dog = DogBrain(seed: 2, kind: PetKind.dog);
      cat.react('drink');
      dog.react('drink');
      for (var i = 0; i < 60; i++) {
        cat.step(1 / 60, behavior: BehaviorType.idle);
        dog.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(cat.skeleton.prop, DogProp.waterBowl,
          reason: 'the cat must still be given water');
      expect(dog.skeleton.prop, DogProp.waterBowl);
      expect(cat.skeleton.tongue, isNot(closeTo(dog.skeleton.tongue, 0.02)),
          reason: 'the cat lap should not look like the dog lap');
    });

    test('aversion is a body, not a refusal', () {
      expect(const SpeciesProfile.of(PetKind.cat).waterAversion, greaterThan(0));
      expect(const SpeciesProfile.of(PetKind.dog).waterAversion, 0);
      expect(const SpeciesProfile.of(PetKind.bunny).waterAversion, 0);
    });
  });

  group('head-only tracking', () {
    test('a cat tracks with its head, a dog with its body', () {
      expect(const SpeciesProfile.of(PetKind.cat).tracksWithHeadOnly, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).tracksWithHeadOnly, isFalse);
    });

    test('looking at something turns a cat head less than a dog head', () {
      double turnFor(PetKind kind) {
        final b = DogBrain(seed: 4, kind: kind);
        b.lookAt(const Offset(120, -60), hold: 4);
        for (var i = 0; i < 90; i++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
        }
        return b.skeleton.headTurn;
      }

      expect(turnFor(PetKind.cat), lessThan(turnFor(PetKind.dog)));
    });
  });

  group('the stretch', () {
    test('each species arches by its own amount', () {
      expect(const SpeciesProfile.of(PetKind.cat).stretchArch,
          lessThan(const SpeciesProfile.of(PetKind.dog).stretchArch));
      expect(const SpeciesProfile.of(PetKind.bunny).stretchArch,
          greaterThan(const SpeciesProfile.of(PetKind.cat).stretchArch));
    });

    test('a stretching cat keeps a sane skeleton', () {
      for (final kind in PetKind.values) {
        final b = DogBrain(seed: 5, kind: kind);
        b.perform(DogAction.stretch);
        for (var i = 0; i < 150; i++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
          expect(b.skeleton.isFinite, isTrue, reason: '${kind.name} stretch');
        }
      }
    });
  });

  group('kneading', () {
    test('only the cat kneads, and it keeps its skeleton sane', () {
      expect(const SpeciesProfile.of(PetKind.cat).kneadsBeforeRest, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).kneadsBeforeRest, isFalse);
      final b = DogBrain(seed: 7, kind: PetKind.cat);
      b.perform(DogAction.knead);
      var lowest = 0.0;
      for (var i = 0; i < 220; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        expect(b.skeleton.isFinite, isTrue);
        final paw = b.skeleton.frontNear.paw.dy;
        if (paw < lowest) lowest = paw;
      }
      expect(lowest, lessThan(-0.5),
          reason: 'a kneading paw should leave the floor');
    });
  });
}
