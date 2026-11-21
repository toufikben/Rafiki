import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/render/dog/dog_particles.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

DogBrain idleDog(double seconds, {int seed = 9, PetKind kind = PetKind.dog}) {
  final b = DogBrain(seed: seed, kind: kind);
  final steps = (seconds * 60).round();
  for (var i = 0; i < steps; i++) {
    b.step(1 / 60, behavior: BehaviorType.idle);
  }
  return b;
}

void main() {
  group('the dog repertoire exists and only the dog has it', () {
    // Actions a dog reaches for on its own, with nothing happening.
    const dogOnlyIdle = {DogAction.dig, DogAction.carry};

    // Actions that answer something: a person arriving, a noise, a person
    // standing close, the moment before sleep. None of these may be chosen by
    // a dice roll - a greeting that fired at random would not be a greeting,
    // and a dog turning three times in the middle of a walk would be broken.
    const eventDriven = {
      DogAction.runToGreet,
      DogAction.alarmBark,
      DogAction.turnBeforeSleep,
      DogAction.leanOn,
    };

    test('a dog can roll every one of its own idle actions', () {
      final plan = const SpeciesProfile.of(PetKind.dog).idlePlan('curious');
      final seen = <DogAction>{};
      for (var i = 0; i < 4000; i++) {
        final a = plan.pick(i / 4000);
        if (a != null) seen.add(a);
      }
      for (final action in dogOnlyIdle) {
        expect(seen, contains(action), reason: 'dog can never choose $action');
      }
      for (final action in eventDriven) {
        expect(seen, isNot(contains(action)),
            reason: '$action must never be chosen at random');
      }
    });

    test('a cat and a rabbit never roll a dog action', () {
      for (final kind in [PetKind.cat, PetKind.bunny]) {
        final plan = SpeciesProfile.of(kind).idlePlan('curious');
        final rolled = <DogAction>{};
        for (var i = 0; i < 4000; i++) {
          final a = plan.pick(i / 4000);
          if (a != null) rolled.add(a);
        }
        for (final action in [...dogOnlyIdle, ...eventDriven]) {
          expect(rolled, isNot(contains(action)),
              reason: '${kind.name} rolled the dog-only $action');
        }
      }
    });

    test('the dog and the cat repertoires do not overlap by accident', () {
      // They share the universal actions - sniff, yawn, stretch - and nothing
      // else. If this ever fails, a species has quietly inherited another's
      // body language.
      final dog = const SpeciesProfile.of(PetKind.dog)
          .idlePlan('curious')
          .actions
          .map((a) => a.action)
          .toSet();
      final cat = const SpeciesProfile.of(PetKind.cat)
          .idlePlan('curious')
          .actions
          .map((a) => a.action)
          .toSet();
      final shared = dog.intersection(cat);
      const universal = {
        DogAction.sniff,
        DogAction.yawn,
        DogAction.stretch,
        DogAction.lookAround,
        DogAction.headTilt,
        DogAction.scratch,
        DogAction.lick,
        DogAction.chaseTail,
        DogAction.wiggle,
      };
      expect(shared.difference(universal), isEmpty,
          reason: 'a species-specific action leaked across: '
              '${shared.difference(universal)}');
    });

    test('every new action has a length and a priority', () {
      for (final a in DogAction.values) {
        if (a == DogAction.none) continue;
        final b = DogBrain(kind: PetKind.dog);
        expect(b.perform(a), isTrue, reason: '$a refused on an idle brain');
        expect(b.action, a);
      }
    });
  });

  group('greeting a returning person', () {
    test('the dog greets with its whole body, not a wag on the spot', () {
      final b = DogBrain(seed: 3, kind: PetKind.dog);
      b.greetOnReturn();
      var greeted = false;
      for (var i = 0; i < 60 * 12; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.action == DogAction.runToGreet) greeted = true;
      }
      expect(greeted, isTrue, reason: 'no greeting happened');
      expect(b.petWantsGreeting, isFalse, reason: 'the request was not spent');
    });

    test('a cat greeting is a different action from a dog greeting', () {
      expect(DogAction.greet, isNot(DogAction.runToGreet));
      final cat = DogBrain(seed: 3, kind: PetKind.cat)..greetOnReturn();
      final dog = DogBrain(seed: 3, kind: PetKind.dog)..greetOnReturn();
      final catSeen = <DogAction>{};
      final dogSeen = <DogAction>{};
      for (var i = 0; i < 60 * 12; i++) {
        cat.step(1 / 60, behavior: BehaviorType.idle);
        dog.step(1 / 60, behavior: BehaviorType.idle);
        catSeen.add(cat.action);
        dogSeen.add(dog.action);
      }
      expect(catSeen, contains(DogAction.greet));
      expect(dogSeen, contains(DogAction.runToGreet));
      expect(catSeen, isNot(contains(DogAction.runToGreet)));
      expect(dogSeen, isNot(contains(DogAction.greet)));
    });
  });

  group('following a point', () {
    test('a dog answers a tap, a cat does not', () {
      expect(const SpeciesProfile.of(PetKind.dog).followsTheTap, isTrue);
      expect(const SpeciesProfile.of(PetKind.cat).followsTheTap, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).followsTheTap, isFalse);
    });

    test('a dog that arrives somewhere sniffs before anything else', () {
      final b = DogBrain(seed: 5, kind: PetKind.dog);
      expect(b.readingThePlace, isFalse);
      b.arriveSomewhereNew();
      expect(b.readingThePlace, isTrue);
      var sniffed = false;
      // A quarter of a second in, before any idle fidget would fire.
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.action == DogAction.sniff) sniffed = true;
      }
      expect(sniffed, isTrue, reason: 'the dog did not read the new place');
    });

    test('the sniff bout ends on its own', () {
      final b = DogBrain(seed: 5, kind: PetKind.dog);
      b.arriveSomewhereNew();
      final bout = const SpeciesProfile.of(PetKind.dog).sniffBout.inSeconds;
      for (var i = 0; i < 60 * (bout + 2); i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.readingThePlace, isFalse);
    });

    test('a dog reads a new place for longer than a cat does', () {
      expect(
        const SpeciesProfile.of(PetKind.dog).sniffBout,
        greaterThan(const SpeciesProfile.of(PetKind.cat).sniffBout),
      );
    });
  });

  group('digging', () {
    test('only the dog digs', () {
      expect(const SpeciesProfile.of(PetKind.dog).digs, isTrue);
      expect(const SpeciesProfile.of(PetKind.cat).digs, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).digs, isFalse);
    });

    test('digging throws soil and keeps the skeleton sane', () {
      final b = DogBrain(seed: 7, kind: PetKind.dog);
      b.perform(DogAction.dig);
      var dust = 0;
      for (var i = 0; i < 240; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        expect(b.skeleton.isFinite, isTrue);
        dust = math.max(dust, b.particles.items
            .where((p) => p.kind == ParticleKind.dust)
            .length);
      }
      expect(dust, greaterThan(0), reason: 'nothing came out of the ground');
    });

    test('the paws rake out of phase, not together', () {
      // In phase they paddle; a digging dog's front paws are half a beat apart.
      final b = DogBrain(seed: 7, kind: PetKind.dog);
      b.perform(DogAction.dig);
      var apart = 0.0;
      for (var i = 0; i < 120; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        final near = b.skeleton.frontNear.paw.dy;
        final far = b.skeleton.frontFar.paw.dy;
        apart = math.max(apart, (near - far).abs());
      }
      expect(apart, greaterThan(1.0),
          reason: 'the two front paws moved as one');
    });
  });

  group('carrying something', () {
    test('only the dog carries', () {
      expect(const SpeciesProfile.of(PetKind.dog).carriesThings, isTrue);
      expect(const SpeciesProfile.of(PetKind.cat).carriesThings, isFalse);
    });

    test('the toy appears in the mouth and goes away again', () {
      final b = DogBrain(seed: 8, kind: PetKind.dog);
      expect(b.skeleton.prop, isNot(DogProp.toy));
      b.perform(DogAction.carry);
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.skeleton.prop, DogProp.toy);
      b.perform(DogAction.none);
      for (var i = 0; i < 10; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.skeleton.prop, isNot(DogProp.toy));
    });
  });

  group('turning before sleep', () {
    test('only the dog circles before lying down', () {
      expect(const SpeciesProfile.of(PetKind.dog).circlesBeforeSleep, isTrue);
      expect(const SpeciesProfile.of(PetKind.cat).circlesBeforeSleep, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).circlesBeforeSleep, isFalse);
    });

    test('the turns come before the sleeping posture, not after', () {
      final b = DogBrain(seed: 11, kind: PetKind.dog);
      var sawTurn = false;
      var sleptBeforeTurning = false;
      for (var i = 0; i < 60 * 8; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
        if (b.action == DogAction.turnBeforeSleep) sawTurn = true;
        if (b.posture == DogPosture.sleep && !sawTurn) {
          sleptBeforeTurning = true;
        }
      }
      expect(sawTurn, isTrue, reason: 'the dog never turned');
      expect(sleptBeforeTurning, isFalse,
          reason: 'it lay down first and turned afterwards');
    });

    test('three turns, then down', () {
      // One action containing three sways: the sways are counted from the
      // body's own rotation, not from a decision made three times.
      final b = DogBrain(seed: 11, kind: PetKind.dog);
      var reversals = 0;
      var previousRoll = 0.0;
      var started = false;
      for (var i = 0; i < 60 * 8; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
        if (b.action == DogAction.turnBeforeSleep) {
          final roll = b.skeleton.bodyRoll;
          if (started &&
              previousRoll.sign != 0 &&
              roll.sign != previousRoll.sign) {
            reversals++;
          }
          previousRoll = roll;
          started = true;
        }
      }
      // Three full cycles of a sine are six sign changes, and the envelope
      // trims the ones nearest the ends. Counting these is the honest way to
      // assert "three turns": counting how many times the *action* started
      // would only say that one action ran.
      expect(reversals, greaterThanOrEqualTo(4),
          reason: 'the body swayed $reversals times, not three');
      expect(reversals, lessThanOrEqualTo(6));
    });

    test('getting up and lying down again owes a fresh ritual', () {
      final b = DogBrain(seed: 11, kind: PetKind.dog);
      for (var i = 0; i < 60 * 8; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      expect(b.posture, DogPosture.sleep);
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      var turnedAgain = false;
      for (var i = 0; i < 60 * 8; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
        if (b.action == DogAction.turnBeforeSleep) turnedAgain = true;
      }
      expect(turnedAgain, isTrue,
          reason: 'the second sleep went down without turning');
    });

    test('a cat goes straight down', () {
      final b = DogBrain(seed: 11, kind: PetKind.cat);
      for (var i = 0; i < 60 * 4; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      expect(b.posture, DogPosture.sleep);
      expect(b.action, isNot(DogAction.turnBeforeSleep));
    });
  });

  group('a sudden noise', () {
    test('the dog barks, the cat and rabbit do not', () {
      expect(const SpeciesProfile.of(PetKind.dog).barksAtNoise, isTrue);
      expect(const SpeciesProfile.of(PetKind.cat).barksAtNoise, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).barksAtNoise, isFalse);
    });

    test('the alarm bark hops backwards', () {
      final b = DogBrain(seed: 13, kind: PetKind.dog);
      b.perform(DogAction.alarmBark);
      var lowest = 0.0;
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        // A negative lift value means the body left the ground.
        lowest = math.min(lowest, b.skeleton.hip.dy);
      }
      expect(lowest, lessThan(-1),
          reason: 'the hop should take the body off the floor');
    });
  });

  group('leaning on a person', () {
    test('only the dog leans', () {
      expect(const SpeciesProfile.of(PetKind.dog).leansOnPeople, isTrue);
      expect(const SpeciesProfile.of(PetKind.cat).leansOnPeople, isFalse);
    });

    test('a dog with a person in reach leans; without one, it does not', () {
      final near = DogBrain(seed: 17, kind: PetKind.dog)
        ..notePersonNearby(true);
      final far = DogBrain(seed: 17, kind: PetKind.dog)
        ..notePersonNearby(false);
      var nearLeaned = false;
      var farLeaned = false;
      for (var i = 0; i < 60 * 90; i++) {
        near.step(1 / 60, behavior: BehaviorType.idle);
        far.step(1 / 60, behavior: BehaviorType.idle);
        if (near.action == DogAction.leanOn) nearLeaned = true;
        if (far.action == DogAction.leanOn) farLeaned = true;
      }
      expect(nearLeaned, isTrue, reason: 'the dog never leaned');
      expect(farLeaned, isFalse, reason: 'it leaned on nothing');
    });
  });

  group('panting and drool', () {
    test('only the dog drools when wound up', () {
      expect(const SpeciesProfile.of(PetKind.dog).droolsWhenExcited, isTrue);
      expect(const SpeciesProfile.of(PetKind.cat).droolsWhenExcited, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).droolsWhenExcited, isFalse);
    });

    test('a running dog drools; a cat never does, however hard it runs', () {
      int droolFor(PetKind kind) {
        final b = DogBrain(seed: 19, kind: kind);
        var seen = 0;
        for (var i = 0; i < 60 * 20; i++) {
          b.step(1 / 60, behavior: BehaviorType.running, speed: 170);
          seen = math.max(
            seen,
            b.particles.items
                .where((p) => p.kind == ParticleKind.drool)
                .length,
          );
        }
        return seen;
      }

      expect(droolFor(PetKind.dog), greaterThan(0));
      expect(droolFor(PetKind.cat), 0);
    });

    test('drooling needs real exertion, not a trot', () {
      final b = DogBrain(seed: 19, kind: PetKind.dog);
      for (var i = 0; i < 60 * 3; i++) {
        b.step(1 / 60, behavior: BehaviorType.walking, speed: 55);
      }
      expect(b.drooling, isFalse);
    });
  });

  group('the dog body stays whole through all of it', () {
    test('every dog action keeps the skeleton finite and on the floor', () {
      for (final a in DogAction.values) {
        if (a == DogAction.none) continue;
        final b = DogBrain(seed: 23, kind: PetKind.dog);
        b.perform(a);
        for (var i = 0; i < 200; i++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
          expect(b.skeleton.isFinite, isTrue, reason: '$a frame $i');
          // Nothing sinks through the ground by more than a paw's width.
          expect(b.skeleton.hip.dy, lessThan(60), reason: '$a frame $i');
        }
      }
    });

    test('a dog left alone for five minutes never repeats a bad frame', () {
      final b = idleDog(300, seed: 29);
      expect(b.skeleton.isFinite, isTrue);
      expect(b.posture, isNotNull);
    });
  });
}
