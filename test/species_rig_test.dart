import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

void main() {
  for (final kind in PetKind.values) {
    group(kind.name, () {
      test('standing still, the paws rest on the ground', () {
        final b = DogBrain(seed: 2, kind: kind);
        for (var i = 0; i < 120; i++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
        }
        final s = b.skeleton;
        expect(s.isFinite, isTrue);
        for (final leg in [s.frontNear, s.backNear]) {
          expect(leg.paw.dy, closeTo(0, 2.5),
              reason: '${kind.name} paw on the ground');
        }
      });

      test('every gait, posture and action keeps the skeleton sane', () {
        final b = DogBrain(seed: 5, kind: kind);
        for (final behavior in BehaviorType.values) {
          for (var i = 0; i < 90; i++) {
            b.step(1 / 60,
                behavior: behavior,
                speed: behavior == BehaviorType.running ? 170 : 60);
            expect(b.skeleton.isFinite, isTrue,
                reason: '${kind.name} $behavior');
          }
        }
        for (final a in [
          'feed',
          'drink',
          'play',
          'pet',
          'clean',
          'sleep',
          'refuse',
          'evolved'
        ]) {
          b.react(a);
          for (var i = 0; i < 60; i++) {
            b.step(1 / 60, behavior: BehaviorType.idle);
          }
          expect(b.skeleton.isFinite, isTrue, reason: '${kind.name} $a');
        }
        expect(b.skeleton.tail.length,
            SpeciesProportions.of(kind).tailSegments + 1);
      });
    });
  }

  test('a rabbit rises and falls with every hop', () {
    final b = DogBrain(seed: 3, kind: PetKind.bunny);
    var low = 0.0;
    var high = -1000.0;
    for (var i = 0; i < 240; i++) {
      b.step(1 / 60, behavior: BehaviorType.walking, speed: 60);
      if (i < 60) continue;
      final h = -b.skeleton.hip.dy;
      low = low == 0 ? h : (h < low ? h : low);
      high = h > high ? h : high;
    }
    expect(high - low, greaterThan(5), reason: 'the hop lifts the body');
  });

  test('looks: each species gets its own coats; old pets stay classic', () {
    expect(DogLook.fromSeed(-9223372036854775808).coatId, 'caramel');
    expect(DogLook.coatsFor(PetKind.cat).map((c) => c.id), contains('siamese'));
    expect(DogLook.fromSeed(42, kind: PetKind.cat).kind, PetKind.cat);
    expect(DogLook.fromSeed(42, kind: PetKind.cat).perkyEars, isTrue);
    expect(DogLook.fromSeed(7, kind: PetKind.bunny).kind, PetKind.bunny);
    expect(PetKind.of('cat'), PetKind.cat);
    expect(PetKind.of('anything'), PetKind.dog);
  });

  group('SpeciesProfile', () {
    // The refactor's whole promise is that a species is described in one place
    // and every part of the brain reads from it. These tests fail if a species
    // is ever added to PetKind and left undescribed - which is exactly the bug
    // the old scattered `if (kind == ...)` checks produced silently.

    test('every species describes itself completely', () {
      for (final kind in PetKind.values) {
        final p = SpeciesProfile.of(kind);
        expect(p.jumpHeight, greaterThan(0), reason: '${kind.name} jump');
        expect(p.hindFootAngle.distance, closeTo(1, 0.01),
            reason: '${kind.name} foot angle must be a unit vector');
        expect(p.strokeLimit.inSeconds, greaterThan(0),
            reason: '${kind.name} stroke limit');
        expect(p.idlePace, greaterThan(0), reason: '${kind.name} idle pace');
        // `GR-01`: a species carries its own rest shape plus the eight postures
        // every animal shares. It does **not** carry the other species' rest
        // shapes - a cat has no sphinx and a dog has no loaf - which is the
        // point of the feature and also why `_table[posture]` falls back to the
        // generic lie instead of null-checking.
        //
        // The old assertion here was `keys.toSet() == DogPosture.values.toSet()`,
        // which was true only while all three species shared one table. It is
        // now false by design, so it is replaced rather than deleted: the
        // requirement (no posture is silently missing) is still checked, on the
        // set of postures that species actually owns.
        expect(p.postures.keys, contains(p.restPosture),
            reason: '${kind.name} must define its own rest shape');
        // A species owns exactly one of the three rest shapes, so the other two
        // are the only postures it is allowed to be missing.
        const restShapes = {
          DogPosture.loaf,
          DogPosture.sphinx,
          DogPosture.flopped,
        };
        final notRequired = restShapes.difference({p.restPosture});
        for (final posture in DogPosture.values) {
          if (notRequired.contains(posture)) continue;
          expect(p.postures[posture], isNotNull,
              reason: '${kind.name} is missing ${posture.name}');
        }
      }
    });

    test('no species carries another species rest shape', () {
      // The feature would be decoration if a cat's table also had a sphinx:
      // the fallback would never fire and `restPosture` would be unreachable.
      expect(
        PostureTargets.catTable.containsKey(DogPosture.sphinx),
        isFalse,
        reason: 'a cat does not sphinx',
      );
      expect(
        PostureTargets.table.containsKey(DogPosture.loaf),
        isFalse,
        reason: 'a dog does not loaf',
      );
      expect(
        PostureTargets.bunnyTable.containsKey(DogPosture.sphinx),
        isFalse,
        reason: 'a rabbit does not sphinx',
      );
    });

    test('gait choice is monotonic: a faster animal never gets a slower gait',
        () {
      // A species whose thresholds cross would visibly stutter - walk, trot,
      // walk again - as it accelerates. Pin the ordering at every speed.
      for (final kind in PetKind.values) {
        final p = SpeciesProfile.of(kind);
        double? lastStride;
        for (var ground = 0.0; ground <= 300; ground += 5) {
          final stride = p.gaitFor(ground).stride;
          if (lastStride != null) {
            expect(stride, greaterThanOrEqualTo(lastStride),
                reason: '${kind.name} gait slowed down at speed $ground');
          }
          lastStride = stride;
        }
      }
    });

    test('a rabbit never pants and never wags; a dog does both', () {
      // The two facts that most make the animals feel different, pinned so a
      // future refactor cannot quietly re-unify them.
      expect(const SpeciesProfile.of(PetKind.bunny).pants, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).wagsTail, isFalse);
      expect(const SpeciesProfile.of(PetKind.dog).pants, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).wagsTail, isTrue);
      // A rabbit's scut is inert no matter how happy it is.
      final bunny = const SpeciesProfile.of(PetKind.bunny);
      expect(
        bunny
            .tailWag(
              mood: PetEmotion.joy,
              asleep: false,
              carriageWag: 5,
              blissful: true,
              playing: true,
            )
            .hz,
        0.0,
      );
    });

    test('a stroked cat gives up sooner than a dog', () {
      expect(
        const SpeciesProfile.of(PetKind.cat).strokeLimit,
        lessThan(const SpeciesProfile.of(PetKind.dog).strokeLimit),
      );
    });
  });

  group('idle behaviour: species × personality', () {
    // Before BH-01/BH-02, a lazy cat and a cheeky cat were the same animal:
    // _speciesIdle took the mood and ignored personality entirely. These tests
    // assert the fifteen combinations are actually fifteen, not one.

    test('every species and personality yields a usable plan', () {
      const personalities = [
        'playful',
        'shy',
        'lazy',
        'curious',
        'cheeky',
      ];
      for (final kind in PetKind.values) {
        for (final p in personalities) {
          final plan = const SpeciesProfile.of(PetKind.dog).idlePlan(p);
          final own = SpeciesProfile.of(kind).idlePlan(p);
          expect(own.actions, isNotEmpty,
              reason: '${kind.name}/$p had no idle actions');
          expect(own.pace, greaterThan(0), reason: '${kind.name}/$p pace');
          expect(own.settleChance, inInclusiveRange(0.0, 0.85));
          expect(own.actions.every((a) => a.weight > 0), isTrue,
              reason: '${kind.name}/$p has a zero-weight action');
          // A plan must be able to produce some action for any roll.
          expect(own.pick(0.0), isNotNull);
          expect(own.pick(0.999999), isNotNull);
          // Guard against the plan accidentally being the dog's.
          //
          // Compared by action set, not by count: a count was the cheap
          // version of this check and it was wrong twice - it passed while the
          // sets were identical and failed the moment a species gained an
          // action the other lacks. Two species with eleven actions each and
          // nothing in common are not the same plan.
          if (kind != PetKind.dog && p == 'playful') {
            final ownSet = own.actions.map((a) => a.action).toSet();
            final dogSet = plan.actions.map((a) => a.action).toSet();
            expect(ownSet, isNot(equals(dogSet)),
                reason: '${kind.name} has the dog repertoire');
          }
        }
      }
    });

    test('a lazy animal is stiller than a playful one of the same species', () {
      for (final kind in PetKind.values) {
        final lazy = SpeciesProfile.of(kind).idlePlan('lazy');
        final playful = SpeciesProfile.of(kind).idlePlan('playful');
        expect(lazy.pace, greaterThan(playful.pace),
            reason: '${kind.name}: lazy must fidget less often');
        expect(lazy.settleChance, greaterThan(playful.settleChance),
            reason: '${kind.name}: lazy must lie down more');
        expect(lazy.lieChance, greaterThan(playful.lieChance),
            reason: '${kind.name}: lazy must prefer lying to sitting');
        expect(lazy.restLength, greaterThan(playful.restLength),
            reason: '${kind.name}: lazy must rest longer');
      }
    });

    test('personality reweights play and curiosity in opposite directions', () {
      for (final kind in PetKind.values) {
        final profile = SpeciesProfile.of(kind);
        double weightOf(IdlePlan plan, Set<DogAction> actions) => plan.actions
            .where((a) => actions.contains(a.action))
            .fold<double>(0, (sum, a) => sum + a.weight);
        const playfulActs = {DogAction.chaseTail, DogAction.wiggle};
        const watchActs = {
          DogAction.sniff,
          DogAction.lookAround,
          DogAction.headTilt
        };

        final playful = profile.idlePlan('playful');
        final shy = profile.idlePlan('shy');
        expect(weightOf(playful, playfulActs),
            greaterThan(weightOf(shy, playfulActs)),
            reason: '${kind.name}: playful must play more than shy');
        expect(
            weightOf(shy, watchActs), greaterThan(weightOf(playful, watchActs)),
            reason: '${kind.name}: shy must watch more than playful');
      }
    });

    test('a cat grooms more than a dog, whatever the personality', () {
      for (final p in ['playful', 'shy', 'lazy', 'curious', 'cheeky']) {
        double groomWeight(IdlePlan plan) => plan.actions
            .where((a) => a.action == DogAction.lick)
            .fold<double>(0, (sum, a) => sum + a.weight);
        expect(
          groomWeight(const SpeciesProfile.of(PetKind.cat).idlePlan(p)),
          greaterThan(
              groomWeight(const SpeciesProfile.of(PetKind.dog).idlePlan(p))),
          reason: 'cat grooming should dominate at personality $p',
        );
      }
    });

    test('an unknown personality is an average animal, not a broken one', () {
      final plan = const SpeciesProfile.of(PetKind.dog).idlePlan('nonsense');
      final empty = const SpeciesProfile.of(PetKind.dog).idlePlan('');
      expect(plan.actions, isNotEmpty);
      expect(plan.pace, closeTo(empty.pace, 1e-9));
      expect(plan.settleChance, closeTo(empty.settleChance, 1e-9));
    });

    test('pick() covers the whole weighted range without clustering', () {
      // Sample the roll space and confirm every action in a repertoire is
      // reachable - a bisecting bug here would silently delete an animation.
      final plan = const SpeciesProfile.of(PetKind.dog).idlePlan('curious');
      final seen = <DogAction>{};
      for (var i = 0; i < 1000; i++) {
        final a = plan.pick(i / 1000);
        if (a != null) seen.add(a);
      }
      expect(seen.length, plan.actions.length);
    });
  });

  group('patience', () {
    /// Strokes the animal for [seconds], feeding it small movements.
    DogBrain strokeFor(PetKind kind, double seconds) {
      final b = DogBrain(seed: 4, kind: kind);
      b.strokeStart(const Offset(0, -40));
      final steps = (seconds * 60).round();
      for (var i = 0; i < steps; i++) {
        b.strokeMove(const Offset(0, -40), const Offset(3, 0));
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      return b;
    }

    test('a cat stops enjoying being stroked long before a dog does', () {
      // The species' tolerance is the whole point: petted for 100 seconds, a
      // cat has had enough and a dog has not.
      final cat = strokeFor(PetKind.cat, 100);
      final dog = strokeFor(PetKind.dog, 100);
      expect(cat.posture, isNot(DogPosture.stand),
          reason: 'the cat should have reacted to too much petting');
      expect(dog.posture, DogPosture.stand,
          reason: 'a dog should still be standing there enjoying it');
    });

    test('the cat reacts once, not every frame after the threshold', () {
      // A cue or posture change per frame would make the animal vibrate.
      final b = strokeFor(PetKind.cat, 60);
      final first = b.posture;
      for (var i = 0; i < 180; i++) {
        b.strokeMove(const Offset(0, -40), const Offset(3, 0));
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.posture, first, reason: 'the reaction must not repeat');
    });

    test('lifting the hand resets patience, so it is about the stroke', () {
      final cat = strokeFor(PetKind.cat, 100);
      expect(cat.posture, isNot(DogPosture.stand));
      cat.strokeEnd();
      cat.step(1 / 60, behavior: BehaviorType.idle);
      cat.strokeStart(const Offset(0, -40));
      for (var i = 0; i < 30; i++) {
        cat.strokeMove(const Offset(0, -40), const Offset(2, 0));
        cat.step(1 / 60, behavior: BehaviorType.idle);
      }
      // A fresh stroke on a cat that had had enough starts gaining again.
      expect(cat.bliss, greaterThan(0.05));
    });

    test('boredom ends in a species-appropriate posture, once', () {
      for (final kind in PetKind.values) {
        final b = DogBrain(seed: 9, kind: kind);
        final limit = SpeciesProfile.of(kind).boredomLimit.inSeconds;
        // Idle well past the limit.
        for (var i = 0; i < (limit + 20) * 60; i++) {
          b.step(1 / 60, behavior: BehaviorType.idle);
        }
        expect(b.posture, SpeciesProfile.of(kind).boredPosture,
            reason: '${kind.name} should have given up after $limit s');
        expect(b.posture, isNot(DogPosture.sleep),
            reason: '${kind.name}: sleep belongs to the behaviour engine');
      }
    });

    test('any stimulation postpones boredom', () {
      final b = DogBrain(seed: 11, kind: PetKind.cat);
      final limit = const SpeciesProfile.of(PetKind.cat).boredomLimit.inSeconds;
      // Stay busy for longer than the limit, in bursts shorter than it.
      for (var round = 0; round < 3; round++) {
        for (var i = 0; i < (limit - 10) * 60; i++) {
          b.step(1 / 60, behavior: BehaviorType.walking, speed: 40);
        }
        expect(
            b.posture, isNot(const SpeciesProfile.of(PetKind.cat).boredPosture),
            reason: 'walking is not boredom');
      }
    });
  });
}
