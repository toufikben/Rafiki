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
          expect(leg.paw.dy, closeTo(0, 2.5), reason: '${kind.name} paw on the ground');
        }
      });

      test('every gait, posture and action keeps the skeleton sane', () {
        final b = DogBrain(seed: 5, kind: kind);
        for (final behavior in BehaviorType.values) {
          for (var i = 0; i < 90; i++) {
            b.step(1 / 60, behavior: behavior, speed: behavior == BehaviorType.running ? 170 : 60);
            expect(b.skeleton.isFinite, isTrue, reason: '${kind.name} $behavior');
          }
        }
        for (final a in ['feed', 'drink', 'play', 'pet', 'clean', 'sleep', 'refuse', 'evolved']) {
          b.react(a);
          for (var i = 0; i < 60; i++) {
            b.step(1 / 60, behavior: BehaviorType.idle);
          }
          expect(b.skeleton.isFinite, isTrue, reason: '${kind.name} $a');
        }
        expect(b.skeleton.tail.length, SpeciesProportions.of(kind).tailSegments + 1);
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
        expect(p.postures.keys.toSet(), DogPosture.values.toSet(),
            reason: '${kind.name} must define every posture');
        for (final posture in DogPosture.values) {
          expect(p.postures[posture], isNotNull,
              reason: '${kind.name} is missing ${posture.name}');
        }
      }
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
        bunny.tailWag(
          mood: PetEmotion.joy,
          asleep: false,
          carriageWag: 5,
          blissful: true,
          playing: true,
        ).hz,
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
}
