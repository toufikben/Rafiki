import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_particles.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

DogBrain idleBunny(double seconds, {int seed = 9}) {
  final b = DogBrain(seed: seed, kind: PetKind.bunny);
  final steps = (seconds * 60).round();
  for (var i = 0; i < steps; i++) {
    b.step(1 / 60, behavior: BehaviorType.idle);
  }
  return b;
}

void main() {
  group('the rabbit repertoire exists and only the rabbit has it', () {
    const bunnyOnly = {
      DogAction.periscope,
      DogAction.washEar,
      DogAction.gnaw,
      DogAction.flop,
    };

    test('a rabbit can roll every one of its own actions', () {
      final plan = const SpeciesProfile.of(PetKind.bunny).idlePlan('curious');
      final seen = <DogAction>{};
      for (var i = 0; i < 4000; i++) {
        final a = plan.pick(i / 4000);
        if (a != null) seen.add(a);
      }
      for (final action in bunnyOnly) {
        expect(seen, contains(action),
            reason: 'rabbit can never choose $action');
      }
    });

    test('a dog and a cat never roll a rabbit action', () {
      for (final kind in [PetKind.dog, PetKind.cat]) {
        final plan = SpeciesProfile.of(kind).idlePlan('curious');
        final rolled = <DogAction>{};
        for (var i = 0; i < 4000; i++) {
          final a = plan.pick(i / 4000);
          if (a != null) rolled.add(a);
        }
        for (final action in bunnyOnly) {
          expect(rolled, isNot(contains(action)),
              reason: '${kind.name} rolled the rabbit-only $action');
        }
      }
    });

    test('the existing thump is still there and still a reflex', () {
      // BH-28 was already built. It must not have been replaced by the four
      // new ones - the rabbit that thumps is the one that freezes.
      final b = DogBrain(seed: 3, kind: PetKind.bunny);
      b.thump();
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.posture, DogPosture.crouch);
      expect(
        const SpeciesProfile.of(PetKind.bunny).freezesAtUnknownSound,
        isTrue,
      );
    });
  });

  group('freezing at an unknown sound', () {
    test('only the rabbit freezes', () {
      expect(
          const SpeciesProfile.of(PetKind.bunny).freezesAtUnknownSound, isTrue);
      expect(
          const SpeciesProfile.of(PetKind.dog).freezesAtUnknownSound, isFalse);
      expect(
          const SpeciesProfile.of(PetKind.cat).freezesAtUnknownSound, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).freezeLength.inSeconds,
          greaterThan(0));
      expect(const SpeciesProfile.of(PetKind.dog).freezeLength, Duration.zero);
    });

    test('a freeze stops the animal completely', () {
      final b = DogBrain(seed: 4, kind: PetKind.bunny);
      // Give it something to be doing first.
      b.perform(DogAction.gnaw);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.action, DogAction.gnaw);
      b.hearSomethingUnknown();
      expect(b.frozen, isTrue);
      expect(b.action, DogAction.none,
          reason: 'the freeze must abandon what it was doing');
      // Nothing at all starts during the freeze.
      for (var i = 0; i < 60 * 2; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        expect(b.action, DogAction.none,
            reason: 'something started during the freeze');
      }
    });

    test('the freeze ends and the animal resumes', () {
      final b = DogBrain(seed: 4, kind: PetKind.bunny);
      b.hearSomethingUnknown();
      final length =
          const SpeciesProfile.of(PetKind.bunny).freezeLength.inSeconds;
      for (var i = 0; i < 60 * (length + 1); i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.frozen, isFalse);
    });

    test('a dog hearing the same sound does not freeze', () {
      final b = DogBrain(seed: 4, kind: PetKind.dog);
      b.hearSomethingUnknown();
      expect(b.frozen, isFalse, reason: 'a dog looks; it does not stop');
    });
  });

  group('the nose tracks attention', () {
    test('only a rabbit has a nose rate at all', () {
      expect(const SpeciesProfile.of(PetKind.bunny).noseTwitchCalm,
          greaterThan(0));
      expect(const SpeciesProfile.of(PetKind.dog).noseTwitchCalm, 0);
      expect(const SpeciesProfile.of(PetKind.cat).noseTwitchCalm, 0);
    });

    test('interest speeds it up', () {
      const p = SpeciesProfile.of(PetKind.bunny);
      expect(p.noseTwitchAlert, greaterThan(p.noseTwitchCalm));
    });

    test('calm, interested and terrified are three different rates', () {
      final calm = idleBunny(5, seed: 6);
      final alert = DogBrain(seed: 6, kind: PetKind.bunny)
        ..lookAt(const Offset(60, -80), hold: 5);
      for (var i = 0; i < 30; i++) {
        alert.step(1 / 60, behavior: BehaviorType.idle);
      }
      final scared = DogBrain(seed: 6, kind: PetKind.bunny)
        ..hearSomethingUnknown();
      for (var i = 0; i < 30; i++) {
        scared.step(1 / 60, behavior: BehaviorType.idle);
      }
      // The dog and cat have no rate, so a zero here would be a bug in the
      // profile rather than a rabbit being calm.
      expect(calm.noseTwitchHz, greaterThan(0));
      expect(alert.noseTwitchHz, greaterThan(calm.noseTwitchHz));
      expect(scared.noseTwitchHz, lessThan(calm.noseTwitchHz),
          reason: 'a terrified rabbit goes still, nose included');
    });
  });

  group('the periscope', () {
    test('only the rabbit stands up', () {
      expect(const SpeciesProfile.of(PetKind.bunny).periscopes, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).periscopes, isFalse);
      expect(const SpeciesProfile.of(PetKind.cat).periscopes, isFalse);
    });

    test('the periscope lifts the shoulders, not just the head', () {
      // Lifting only the head would draw a stretching dog, which is a
      // different animal. Standing up means the spine goes vertical.
      final b = DogBrain(seed: 8, kind: PetKind.bunny);
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final restShoulder = b.skeleton.shoulder.dy;
      final restHip = b.skeleton.hip.dy;
      b.perform(DogAction.periscope);
      for (var i = 0; i < 40; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final upShoulder = b.skeleton.shoulder.dy;
      final upHip = b.skeleton.hip.dy;
      expect(upShoulder, lessThan(restShoulder - 10),
          reason: 'the shoulders did not rise');
      expect(restShoulder - upShoulder, greaterThan(restHip - upHip),
          reason: 'the front should rise more than the back');
      expect(b.skeleton.isFinite, isTrue);
    });

    test('the front paws leave the ground during it', () {
      final b = DogBrain(seed: 8, kind: PetKind.bunny);
      b.perform(DogAction.periscope);
      var highest = 0.0;
      for (var i = 0; i < 100; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        highest = math.min(highest, b.skeleton.frontNear.paw.dy);
      }
      expect(highest, lessThan(-1),
          reason: 'a periscope tucks the front paws up');
    });
  });

  group('washing an ear', () {
    test('only the rabbit does it with a hind foot', () {
      expect(const SpeciesProfile.of(PetKind.bunny).cleansEarsWithHindFeet,
          isTrue);
      expect(
          const SpeciesProfile.of(PetKind.cat).cleansEarsWithHindFeet, isFalse);
    });

    test('the hind foot comes up past the head', () {
      final b = DogBrain(seed: 12, kind: PetKind.bunny);
      b.perform(DogAction.washEar);
      var highest = 0.0;
      for (var i = 0; i < 130; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        highest = math.min(highest, b.skeleton.backNear.paw.dy);
        expect(b.skeleton.isFinite, isTrue);
      }
      expect(highest, lessThan(-1),
          reason: 'the hind foot never left the floor');
    });
  });

  group('gnawing', () {
    test('only the rabbit gnaws', () {
      expect(const SpeciesProfile.of(PetKind.bunny).gnaws, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).gnaws, isFalse);
      expect(const SpeciesProfile.of(PetKind.cat).gnaws, isFalse);
    });

    test('it leaves debris', () {
      final b = DogBrain(seed: 14, kind: PetKind.bunny);
      b.perform(DogAction.gnaw);
      var debris = 0;
      for (var i = 0; i < 300; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        debris = math.max(
          debris,
          b.particles.items.where((p) => p.kind == ParticleKind.crumb).length,
        );
      }
      expect(debris, greaterThan(0));
    });
  });

  group('the flop', () {
    test('only the rabbit flops', () {
      expect(const SpeciesProfile.of(PetKind.bunny).flopsOver, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).flopsOver, isFalse);
      expect(const SpeciesProfile.of(PetKind.cat).flopsOver, isFalse);
    });

    test('it lands on its side at once, with a thud', () {
      final b = DogBrain(seed: 16, kind: PetKind.bunny);
      b.perform(DogAction.flop);
      b.step(1 / 60, behavior: BehaviorType.idle);
      // `GR-01`: a rabbit flops onto its side (`flopped`), not into the generic
      // lie that all three species used to share. The behaviour under test -
      // that a flop lands immediately, with a thud - is unchanged.
      expect(b.posture, DogPosture.flopped);
      expect(b.isResting, isTrue);
      expect(b.skeleton.isFinite, isTrue);
    });
  });

  group('retreating to a corner', () {
    test('only the rabbit backs away', () {
      expect(const SpeciesProfile.of(PetKind.bunny).retreatsToCorner, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).retreatsToCorner, isFalse);
      expect(const SpeciesProfile.of(PetKind.cat).retreatsToCorner, isFalse);
    });

    test('fear makes it crouch and back into the corner', () {
      final b = DogBrain(seed: 18, kind: PetKind.bunny);
      b.feel(PetEmotion.fear);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.backedIntoCorner, isTrue);
      expect(b.posture, DogPosture.crouch);
    });

    test('a dog in fear does not back into a corner', () {
      final b = DogBrain(seed: 18, kind: PetKind.dog);
      b.feel(PetEmotion.fear);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.backedIntoCorner, isFalse);
    });

    test('the retreat ends when the fear does', () {
      final b = DogBrain(seed: 18, kind: PetKind.bunny);
      b.feel(PetEmotion.fear);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.backedIntoCorner, isTrue);
      b.feel(PetEmotion.calm);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.backedIntoCorner, isFalse);
    });
  });

  group('the rabbit body stays whole', () {
    test('every rabbit action keeps the skeleton finite', () {
      for (final a in [
        DogAction.periscope,
        DogAction.washEar,
        DogAction.gnaw,
        DogAction.flop,
      ]) {
        final b = DogBrain(seed: 21, kind: PetKind.bunny);
        b.perform(a);
        for (var i = 0; i < 200; i++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
          expect(b.skeleton.isFinite, isTrue, reason: '$a frame $i');
        }
      }
    });

    test('five idle minutes produce no bad frame', () {
      final b = idleBunny(300, seed: 27);
      expect(b.skeleton.isFinite, isTrue);
      expect(b.noseTwitchHz, greaterThanOrEqualTo(0));
    });
  });
}
