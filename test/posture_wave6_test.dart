import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_painter.dart';
import 'package:rafiq/render/dog/dog_rig.dart';

/// Wave 6 — `GR-01`, three animals at rest are three silhouettes.
///
/// The plan asked for `CatPosture.loaf`, `dogSphinx`, `bunnyFlopped` and
/// `bunnyPeriscope`. Only the periscope existed (as an action), and all three
/// species shared one generic `lie`. This file asserts the shapes are genuinely
/// different *and* that they are reachable, which is the Wave 4 lesson: a value
/// that is right and a posture nothing ever enters is not a feature.
void main() {
  DogBrain brainOf(PetKind kind, {double growth = 1.0}) =>
      DogBrain(seed: 7, kind: kind, growth: growth);

  /// The paw and hip geometry the solver produced, which is what actually
  /// reaches the painter.
  ({double hipH, double shoulderH, double frontPawX, double headH}) geometryOf(
    DogBrain brain,
  ) {
    final s = brain.skeleton;
    return (
      hipH: s.hip.dy,
      shoulderH: s.shoulder.dy,
      frontPawX: s.frontNear.paw.dx - s.shoulder.dx,
      headH: s.headCenter.dy,
    );
  }

  group('GR-01 each species rests in its own shape', () {
    test('a cat loafs, a dog sphinxes, a rabbit flops', () {
      expect(
        const SpeciesProfile.of(PetKind.cat).restPosture,
        DogPosture.loaf,
      );
      expect(
        const SpeciesProfile.of(PetKind.dog).restPosture,
        DogPosture.sphinx,
      );
      expect(
        const SpeciesProfile.of(PetKind.bunny).restPosture,
        DogPosture.flopped,
      );
    });

    test('the three resting shapes are three different postures', () {
      // If two species shared one, the feature would be decoration.
      final shapes = {
        const SpeciesProfile.of(PetKind.cat).restPosture,
        const SpeciesProfile.of(PetKind.dog).restPosture,
        const SpeciesProfile.of(PetKind.bunny).restPosture,
      };
      expect(shapes.length, 3);
    });

    test('no species rests in the generic lie', () {
      for (final kind in PetKind.values) {
        expect(
          SpeciesProfile.of(kind).restPosture,
          isNot(DogPosture.lie),
          reason: '$kind should have its own resting shape',
        );
      }
    });
  });

  group('GR-01 settle() gives the species shape, not a generic lie', () {
    test('asking a cat to lie down gives a loaf', () {
      final brain = brainOf(PetKind.cat);
      brain.settle(DogPosture.lie, seconds: 60);
      for (var i = 0; i < 60; i++) {
        brain.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      expect(brain.posture, DogPosture.loaf);
    });

    test('asking a dog to lie down gives a sphinx', () {
      final brain = brainOf(PetKind.dog);
      brain.settle(DogPosture.lie, seconds: 60);
      for (var i = 0; i < 60; i++) {
        brain.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      expect(brain.posture, DogPosture.sphinx);
    });

    test('asking a rabbit to lie down gives a flop', () {
      final brain = brainOf(PetKind.bunny);
      brain.settle(DogPosture.lie, seconds: 60);
      for (var i = 0; i < 60; i++) {
        brain.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      expect(brain.posture, DogPosture.flopped);
    });

    test('an explicit posture is honoured as given', () {
      // `settle(sit)` must not be translated into anything.
      final brain = brainOf(PetKind.cat);
      brain.settle(DogPosture.sit, seconds: 60);
      for (var i = 0; i < 60; i++) {
        brain.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      expect(brain.posture, DogPosture.sit);
    });
  });

  group('GR-01 the shapes are geometrically different', () {
    // These compare the *tables*, because `settle(DogPosture.lie)` is itself
    // translated into the species shape - so a simulated "lie" on a cat is a
    // loaf, and comparing two simulations would compare the feature with
    // itself. The numbers are the design intent; the next group proves those
    // numbers reach the skeleton and the canvas.
    PostureTargets targets(PetKind kind, DogPosture posture) =>
        PostureTargets.tableFor(kind)[posture]!;

    test('a cat loaf sits lower than a cat lie', () {
      // The loaf tucks the legs under, so the body is closer to the floor than
      // a stretched-out lie.
      final loaf = targets(PetKind.cat, DogPosture.loaf);
      final lie = targets(PetKind.cat, DogPosture.lie);
      expect(loaf.hipH, lessThan(lie.hipH));
      expect(loaf.shoulderH, lessThan(lie.shoulderH));
    });

    test('a cat loaf brings its paws in under the chest', () {
      // The defining feature of a loaf: no legs showing. A lie leaves the front
      // paws out in front of the body.
      final loaf = targets(PetKind.cat, DogPosture.loaf);
      final lie = targets(PetKind.cat, DogPosture.lie);
      expect(loaf.frontPawX, lessThan(lie.frontPawX));
      expect(loaf.backPawX, lessThan(lie.backPawX));
    });

    test('a dog sphinx keeps its head up where a lie lets it drop', () {
      // The upright head is the whole point of the sphinx: a dog with its chin
      // on the floor is asleep or ill.
      final sphinx = targets(PetKind.dog, DogPosture.sphinx);
      final lie = targets(PetKind.dog, DogPosture.lie);
      expect(sphinx.headH, greaterThan(lie.headH));
    });

    test('a dog sphinx plants its front paws further forward than a lie', () {
      final sphinx = targets(PetKind.dog, DogPosture.sphinx);
      final lie = targets(PetKind.dog, DogPosture.lie);
      expect(sphinx.frontPawX, greaterThan(lie.frontPawX));
    });

    test('a rabbit flop drops its head and throws its hind legs out', () {
      // The flop is the most defenceless shape a rabbit makes.
      final flop = targets(PetKind.bunny, DogPosture.flopped);
      final lie = targets(PetKind.bunny, DogPosture.lie);
      expect(flop.headH, lessThan(lie.headH));
      expect(flop.backPawX, lessThan(lie.backPawX));
    });
  });

  group('GR-01 the target numbers actually reach the body', () {
    // The Wave 4 lesson: a table full of correct numbers that never reaches the
    // skeleton is a table nobody uses. These simulate and read the solved rig.
    ({double hipH, double shoulderH, double frontPawX, double headH}) solved(
      PetKind kind,
      DogPosture posture,
    ) {
      final brain = brainOf(kind)..settle(posture, seconds: 60);
      for (var i = 0; i < 180; i++) {
        brain.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      return geometryOf(brain);
    }

    test('a cat loaf really solves lower than a cat sit', () {
      final loaf = solved(PetKind.cat, DogPosture.loaf);
      final sit = solved(PetKind.cat, DogPosture.sit);
      // Canvas y grows downward, so a lower body is a *larger* dy.
      expect(loaf.hipH, greaterThan(sit.hipH));
    });

    test('a dog sphinx really holds its head above a lie', () {
      final sphinx = solved(PetKind.dog, DogPosture.sphinx);
      // A cat has no sphinx, so asking one falls back to the generic lie -
      // which gives the comparison shape for free.
      final lie = solved(PetKind.cat, DogPosture.sphinx);
      expect(sphinx.headH, lessThan(lie.headH));
    });

    test('a rabbit flop really drops its head below its own sit', () {
      final flop = solved(PetKind.bunny, DogPosture.flopped);
      final sit = solved(PetKind.bunny, DogPosture.sit);
      expect(flop.headH, greaterThan(sit.headH));
    });
  });

  group('GR-01 the new postures actually paint', () {
    /// Paint the animal and prove the canvas was touched.
    ///
    /// The Wave 5 lesson: a painter that is never called is a painter that is
    /// never tested, and a static value assertion passes over a painter that
    /// throws the moment it sees a real Canvas. A picture alone is proof it did
    /// not throw - `toImage` is deliberately avoided, because converting to
    /// pixels needs a real rasteriser and hangs under `flutter test`.
    Picture paintRest(DogPosture posture, PetKind kind) {
      final brain = brainOf(kind)..settle(posture, seconds: 60);
      for (var i = 0; i < 120; i++) {
        brain.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      final recorder = PictureRecorder();
      final painter = DogPainter(
        skeleton: brain.skeleton,
        particles: const [],
      );
      painter.paint(Canvas(recorder), const Size(400, 400));
      return recorder.endRecording();
    }

    test('a cat loaf paints without throwing', () {
      expect(paintRest(DogPosture.loaf, PetKind.cat), isNotNull);
    });

    test('a dog sphinx paints without throwing', () {
      expect(paintRest(DogPosture.sphinx, PetKind.dog), isNotNull);
    });

    test('a rabbit flop paints without throwing', () {
      expect(paintRest(DogPosture.flopped, PetKind.bunny), isNotNull);
    });

    test('the generic lie still paints, so the fallback is intact', () {
      expect(paintRest(DogPosture.lie, PetKind.cat), isNotNull);
    });
  });

  group('GR-01 the rest shapes are reachable from the app', () {
    final brain = File('lib/render/dog/dog_brain.dart').readAsStringSync();

    test('settle() translates a generic lie into the species shape', () {
      expect(brain, contains('_profile.restPosture'));
      expect(brain, contains('posture == DogPosture.lie'));
    });

    test('the idle plan picks the species shape, not a hardcoded lie', () {
      // The two settle-down ternaries used to hardcode `DogPosture.lie`.
      //
      // Matched across whitespace on purpose: `dart format` breaks these
      // ternaries over two lines once the line grows past 80 columns, and a
      // test pinned to one physical line fails on a formatting-only commit
      // while the behaviour is unchanged. What must hold is the *expression*,
      // not where the newline falls.
      final picks = RegExp(
        r'plan\.lieChance\s*\?\s*_profile\.restPosture',
      ).hasMatch(brain);
      expect(picks, isTrue);
      expect(
        RegExp(
          r'_rng\.nextDouble\(\) < 0\.55\s*\?\s*_profile\.restPosture',
        ).hasMatch(brain),
        isTrue,
      );
    });

    test('no internal settle-down site still hardcodes DogPosture.lie', () {
      // Every assignment of `_idlePosture = DogPosture.lie` would bypass the
      // species shape and quietly put a cat back into a dog's lie.
      final hardcoded = RegExp(
        r'_idlePosture = DogPosture\.lie;',
      ).hasMatch(brain);
      expect(hardcoded, isFalse);
    });

    test('the lie-checks use the shared predicate, not == DogPosture.lie', () {
      // A `== DogPosture.lie` check stops matching the moment the species uses
      // its own shape, which is a silent behavioural regression.
      expect(brain, contains('bool get isResting'));
      expect(brain, contains('bool get isRestingIntent'));
      final directChecks = RegExp(
        r'_posture == DogPosture\.lie\b',
      ).allMatches(brain).length;
      expect(directChecks, lessThanOrEqualTo(1));
    });

    test('the screens still ask for a generic lie, which is translated', () {
      // The call sites are deliberately left alone: they mean "settle", and the
      // species decides the shape. This asserts they were not hand-edited into
      // three different species-specific calls.
      final home =
          File('lib/features/home/home_screen.dart').readAsStringSync();
      expect(home, contains('settle(DogPosture.lie'));
    });
  });

  group('GR-01 a posture a species does not have falls back safely', () {
    test('asking a cat to sphinx does not throw', () {
      // A cat has no sphinx in its table. `_table[posture]!` would have thrown
      // a null-check the first time anything asked for it.
      final brain = brainOf(PetKind.cat)
        ..settle(DogPosture.sphinx, seconds: 60);
      expect(
        () {
          for (var i = 0; i < 60; i++) {
            brain.step(1 / 60,
                behavior: BehaviorType.idle,
                speed: 0,
                depthSpeed: 0,
                energy: 0.8);
          }
        },
        returnsNormally,
      );
    });

    test('asking a dog to loaf does not throw', () {
      final brain = brainOf(PetKind.dog)..settle(DogPosture.loaf, seconds: 60);
      expect(
        () {
          for (var i = 0; i < 60; i++) {
            brain.step(1 / 60,
                behavior: BehaviorType.idle,
                speed: 0,
                depthSpeed: 0,
                energy: 0.8);
          }
        },
        returnsNormally,
      );
    });
  });

  group('GR-01 resting shapes survive a juvenile body', () {
    test('a puppy sphinxes rather than falling back to a lie', () {
      // `_grownTable` re-measures every posture for the age, so a new posture
      // must come through the growth path too - a puppy that could not sphinx
      // would be a puppy with an adult's posture table.
      final puppy = brainOf(PetKind.dog, growth: 0.3)
        ..settle(DogPosture.lie, seconds: 60);
      for (var i = 0; i < 120; i++) {
        puppy.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      expect(puppy.posture, DogPosture.sphinx);
    });

    test('a kitten loafs', () {
      final kitten = brainOf(PetKind.cat, growth: 0.3)
        ..settle(DogPosture.lie, seconds: 60);
      for (var i = 0; i < 120; i++) {
        kitten.step(1 / 60,
            behavior: BehaviorType.idle, speed: 0, depthSpeed: 0, energy: 0.8);
      }
      expect(kitten.posture, DogPosture.loaf);
    });
  });
}
