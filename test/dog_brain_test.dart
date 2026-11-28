import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

void main() {
  DogBrain run(
    BehaviorType behavior, {
    double speed = 0,
    double seconds = 2,
    void Function(DogBrain b)? setup,
  }) {
    final brain = DogBrain(seed: 5);
    setup?.call(brain);
    for (var i = 0; i < (seconds * 60).round(); i++) {
      brain.step(1 / 60, behavior: behavior, speed: speed);
    }
    return brain;
  }

  group('two-bone IK', () {
    test('keeps both bone lengths and reaches a reachable target', () {
      const root = Offset(0, -50);
      const target = Offset(10, 0);
      final r = solveTwoBone(
        root: root,
        target: target,
        upper: 30,
        lower: 28,
        bendSign: 1,
      );
      expect((r.joint - root).distance, closeTo(30, 1e-6));
      expect((r.end - r.joint).distance, closeTo(28, 1e-6));
      expect((r.end - target).distance, lessThan(1e-3));
    });

    test('bends toward the requested side', () {
      final front = solveTwoBone(
        root: Offset.zero,
        target: const Offset(0, 40),
        upper: 30,
        lower: 30,
        bendSign: 1,
      );
      final back = solveTwoBone(
        root: Offset.zero,
        target: const Offset(0, 40),
        upper: 30,
        lower: 30,
        bendSign: -1,
      );
      expect(front.joint.dx, greaterThan(0));
      expect(back.joint.dx, lessThan(0));
    });
  });

  test('every posture produces a finite skeleton', () {
    for (final behavior in BehaviorType.values) {
      final brain =
          run(behavior, speed: behavior == BehaviorType.running ? 200 : 0);
      expect(brain.skeleton.isFinite, isTrue, reason: behavior.name);
    }
  });

  test('a standing dog has its paws on the ground', () {
    final s = run(BehaviorType.idle, seconds: 1).skeleton;
    for (final leg in [s.frontNear, s.frontFar, s.backNear, s.backFar]) {
      expect(leg.paw.dy, closeTo(0, 2.5));
    }
  });

  test('a planted paw does not slide while the body walks over it', () {
    // Body moves +x at `speed`; a paw on the ground must move -x in body
    // space at the same speed, so in world space it stays put.
    const speed = 50.0;
    final brain = run(BehaviorType.walking, speed: speed, seconds: 2);
    var worldX = 0.0;
    double? plantedWorld;
    var checked = 0;
    for (var i = 0; i < 120; i++) {
      brain.step(1 / 60, behavior: BehaviorType.walking, speed: speed);
      worldX += speed / 60;
      final paw = brain.skeleton.backNear.paw;
      final onGround = paw.dy > -0.5;
      if (onGround) {
        final w = worldX + paw.dx;
        if (plantedWorld != null) {
          expect((w - plantedWorld).abs(), lessThan(3.0));
          checked++;
        }
        plantedWorld = w;
      } else {
        plantedWorld = null;
      }
    }
    expect(checked, greaterThan(20), reason: 'the paw spent time planted');
  });

  test('walking asks for footsteps; standing still does not', () {
    final walker = run(BehaviorType.walking, speed: 60, seconds: 2);
    expect(walker.drainCues(), contains(DogCue.footstep));
    final stander = run(BehaviorType.idle, seconds: 1);
    expect(stander.drainCues(), isNot(contains(DogCue.footstep)));
  });

  test('a sleeping dog closes its eyes, lies low and snores', () {
    final brain = run(BehaviorType.sleeping, seconds: 3);
    final s = brain.skeleton;
    expect(brain.posture, DogPosture.sleep);
    expect(s.eyeOpen, 0);
    expect(-s.shoulder.dy, lessThan(30));
  });

  test('feeding shows the bowl and the head goes down to it', () {
    final standing = run(BehaviorType.idle, seconds: 1).skeleton;
    final brain =
        run(BehaviorType.idle, seconds: 1, setup: (b) => b.react('feed'));
    expect(brain.skeleton.prop, DogProp.foodBowl);
    expect(
        brain.skeleton.headCenter.dy, greaterThan(standing.headCenter.dy + 10));
    expect(brain.drainCues(), contains(DogCue.crunch));
  });

  test('picked up, the paws leave the ground', () {
    final brain = run(BehaviorType.idle, seconds: 1, setup: (b) => b.pickUp());
    expect(brain.posture, DogPosture.dangle);
    final s = brain.skeleton;
    expect(s.frontNear.paw.dy, lessThan(-5));
  });

  test('stroking makes the dog blissful (happy eyes) and blush', () {
    final brain = run(BehaviorType.idle, seconds: 0.2);
    for (var i = 0; i < 30; i++) {
      brain.strokeMove(const Offset(0, -60), const Offset(4, 0));
      brain.step(1 / 60, behavior: BehaviorType.idle);
    }
    expect(brain.skeleton.happyEyes, greaterThan(0.5));
    expect(brain.skeleton.blush, greaterThan(0.4));
  });

  test('a fear flash tucks the tail below a joyful one', () {
    final scared = run(BehaviorType.idle,
        seconds: 1.5, setup: (b) => b.feel(PetEmotion.fear)).skeleton;
    final happy = run(BehaviorType.idle,
        seconds: 1.5, setup: (b) => b.feel(PetEmotion.joy)).skeleton;
    // Canvas y grows downward: a lower tail tip has a larger y.
    expect(scared.tail.last.dy, greaterThan(happy.tail.last.dy));
  });

  test('tail segments keep their length', () {
    final s = run(BehaviorType.playing, seconds: 2).skeleton;
    for (var i = 0; i < s.tail.length - 1; i++) {
      expect((s.tail[i + 1] - s.tail[i]).distance,
          closeTo(DogProportions.tailSegment, 1e-6));
    }
  });

  test('particles stay capped no matter how much love they get', () {
    final brain = DogBrain();
    for (var i = 0; i < 200; i++) {
      brain.particles.hearts(Offset.zero, count: 5);
    }
    expect(brain.particles.items.length, lessThanOrEqualTo(48));
  });
}
