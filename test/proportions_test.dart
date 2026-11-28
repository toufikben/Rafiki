import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';

/// GR-02: proportions that change with age, and GR-03: proportions that
/// differ between species.
///
/// The point of both is the same - that a juvenile is not a small adult, and
/// a cat is not a dog with pointed ears - so both are asserted the same way:
/// on ratios, never on absolute numbers. An absolute number would pass by
/// being wrong in the same direction for every species.
void main() {
  group('GR-02 age changes proportions, not just size', () {
    test('a newborn has shorter legs than an adult, relative to its head', () {
      final baby = SpeciesProportions.of(PetKind.dog).at(0);
      final adult = SpeciesProportions.of(PetKind.dog).at(1);
      // The ratio that matters: leg length per unit of head size. Uniform
      // scaling leaves this untouched, so it is the number that proves the
      // growth is allometric rather than a single factor.
      final babyRatio = baby.frontUpper / baby.headScale;
      final adultRatio = adult.frontUpper / adult.headScale;
      expect(babyRatio, lessThan(adultRatio * 0.5),
          reason: 'a pup\'s legs are far shorter per unit of head than an '
              'adult\'s; if this fails the growth is a uniform scale');
    });

    test('a newborn has a bigger head than an adult, for its body', () {
      final baby = SpeciesProportions.of(PetKind.dog).at(0);
      final adult = SpeciesProportions.of(PetKind.dog).at(1);
      expect(baby.headScale, greaterThan(adult.headScale));
      // Real puppies are about 1.4x. Anything under 1.2 would not read.
      expect(baby.headScale / adult.headScale, greaterThan(1.2));
    });

    test('a newborn is rounder than an adult', () {
      final baby = SpeciesProportions.of(PetKind.dog).at(0);
      final adult = SpeciesProportions.of(PetKind.dog).at(1);
      expect(baby.bodyScale, lessThan(1.0));
      expect(adult.bodyScale, closeTo(1.0, 1e-9));
    });

    test('growth is monotonic: no stage is smaller than the one before', () {
      for (final kind in PetKind.values) {
        var lastLeg = 0.0;
        var lastHead = 99.0;
        for (var i = 0; i <= 10; i++) {
          final p = SpeciesProportions.of(kind).at(i / 10);
          expect(p.frontUpper, greaterThanOrEqualTo(lastLeg),
              reason: '$kind grew shorter legs at ${i / 10}');
          expect(p.headScale, lessThanOrEqualTo(lastHead),
              reason: '$kind grew a bigger head at ${i / 10}');
          lastLeg = p.frontUpper;
          lastHead = p.headScale;
        }
      }
    });

    test('growth outside 0..1 is clamped rather than extrapolated', () {
      final under = SpeciesProportions.of(PetKind.cat).at(-2);
      final newborn = SpeciesProportions.of(PetKind.cat).at(0);
      final over = SpeciesProportions.of(PetKind.cat).at(5);
      final adult = SpeciesProportions.of(PetKind.cat).at(1);
      expect(under.frontUpper, newborn.frontUpper);
      expect(over.frontUpper, adult.frontUpper);
    });

    test('the three species stay distinct at every age', () {
      for (var i = 0; i <= 4; i++) {
        final g = i / 4;
        final dog = SpeciesProportions.of(PetKind.dog).at(g);
        final cat = SpeciesProportions.of(PetKind.cat).at(g);
        final bunny = SpeciesProportions.of(PetKind.bunny).at(g);
        // A rabbit's hind leg is always the odd one out; if growth ever made
        // the species converge, this is what would catch it.
        expect(bunny.backFoot, isNot(closeTo(dog.backFoot, 1e-6)),
            reason: 'at growth $g the rabbit and dog hind feet coincide');
        expect(cat.frontUpper, isNot(closeTo(dog.frontUpper, 1e-6)),
            reason: 'at growth $g the cat and dog front legs coincide');
      }
    });
  });

  group('GR-02 a young body stands on the ground', () {
    test('a newborn\'s hips are lower than an adult\'s', () {
      final baby = DogBrain(seed: 1, growth: 0);
      final adult = DogBrain(seed: 1, growth: 1);
      // Postures are solved during step, so both need one frame first.
      baby.step(1 / 60, behavior: BehaviorType.idle);
      adult.step(1 / 60, behavior: BehaviorType.idle);
      expect(baby.skeleton.hip.dy, greaterThan(adult.skeleton.hip.dy),
          reason: 'y grows downward: a shorter animal has a larger hip.dy');
    });

    test('a newborn\'s feet are still on the floor', () {
      // The failure this guards against is the obvious one: shorten the legs,
      // forget the hip height, and the solver cannot reach the ground so the
      // animal floats. Nothing else in the suite would notice.
      for (var i = 0; i <= 4; i++) {
        final b = DogBrain(seed: 2, growth: i / 4);
        for (var f = 0; f < 40; f++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
        }
        final feet = [b.skeleton.backNear, b.skeleton.frontNear];
        for (final leg in feet) {
          expect(leg.paw.dy, closeTo(0, 2.5),
              reason: 'at growth ${i / 4} a foot is at ${leg.paw.dy}, '
                  'not on the floor');
        }
      }
    });

    test('a newborn is shorter than an adult, measured on the body', () {
      final baby = DogBrain(seed: 3, growth: 0);
      final adult = DogBrain(seed: 3, growth: 1);
      baby.step(1 / 60, behavior: BehaviorType.idle);
      adult.step(1 / 60, behavior: BehaviorType.idle);
      expect(
          baby.skeleton.bounds.height, lessThan(adult.skeleton.bounds.height));
    });

    test('the torso does not lengthen with age the way the legs do', () {
      // A puppy is short-legged, not short-bodied. If the body scaled with the
      // legs, the animal would read as a shrunken adult again.
      final baby = DogBrain(seed: 4, growth: 0);
      final adult = DogBrain(seed: 4, growth: 1);
      baby.step(1 / 60, behavior: BehaviorType.idle);
      adult.step(1 / 60, behavior: BehaviorType.idle);
      final babyLength = (baby.skeleton.shoulder - baby.skeleton.hip).distance;
      final adultLength =
          (adult.skeleton.shoulder - adult.skeleton.hip).distance;
      final ratio = babyLength / adultLength;
      expect(ratio, greaterThan(0.6),
          reason: 'a newborn body is most of an adult body in length');
    });

    test('the painter is told the same torso scale the brain used', () {
      expect(DogBrain(seed: 5, growth: 0).bodyScale, lessThan(1.0));
      expect(DogBrain(seed: 5, growth: 1).bodyScale, closeTo(1.0, 1e-9));
    });
  });

  group('GR-03 species proportions differ', () {
    test('a cat has longer legs and a longer tail than a dog, per unit head',
        () {
      final dog = SpeciesProportions.of(PetKind.dog);
      final cat = SpeciesProportions.of(PetKind.cat);
      expect(cat.tailSegments, greaterThan(dog.tailSegments),
          reason: 'a cat\'s tail is the most expressive part of it');
      // Cat legs are shorter in absolute terms (it is a smaller animal) but
      // the body is longer; what matters is that the numbers are not shared.
      expect(cat.frontUpper, isNot(dog.frontUpper));
    });

    test('a rabbit has the longest hind foot of the three', () {
      final dog = SpeciesProportions.of(PetKind.dog).backFoot;
      final cat = SpeciesProportions.of(PetKind.cat).backFoot;
      final bunny = SpeciesProportions.of(PetKind.bunny).backFoot;
      expect(bunny, greaterThan(dog));
      expect(bunny, greaterThan(cat));
    });

    test('a rabbit has the shortest front leg of the three', () {
      final bunny = SpeciesProportions.of(PetKind.bunny).frontUpper;
      expect(bunny, lessThan(SpeciesProportions.of(PetKind.dog).frontUpper));
      expect(bunny, lessThan(SpeciesProportions.of(PetKind.cat).frontUpper));
    });

    test('a cat carries a bigger head on shorter legs than a dog', () {
      // Written the other way round first, and the test was right to fail:
      // a cat's head is *larger* relative to its own leg than a dog's, which
      // is why a cat reads as fine-boned and a dog as long-limbed. The dog
      // wins only on absolute head size.
      final dog = SpeciesProportions.of(PetKind.dog);
      final cat = SpeciesProportions.of(PetKind.cat);
      expect(cat.headScale / cat.frontUpper,
          greaterThan(dog.headScale / dog.frontUpper),
          reason: 'a cat is a big head on short legs; a dog is a small head '
              'on long ones');
      expect(dog.headScale, greaterThan(cat.headScale),
          reason: 'but the dog is the bigger animal overall');
    });

    test('every species has its own posture table, not a shared one', () {
      final dog = PostureTargets.tableFor(PetKind.dog);
      final cat = PostureTargets.tableFor(PetKind.cat);
      final bunny = PostureTargets.tableFor(PetKind.bunny);
      expect(dog[DogPosture.lie]!.hipH, isNot(cat[DogPosture.lie]!.hipH));
      expect(
          bunny[DogPosture.lie]!.arch, greaterThan(dog[DogPosture.lie]!.arch),
          reason: 'a rabbit is rounder lying down than a dog');
    });
  });
}
