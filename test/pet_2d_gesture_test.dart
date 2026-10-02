import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/pet_2d/flat_dog_motion.dart';
import 'package:rafiq/render/pet_2d/pet_gesture.dart';

/// A dog that only ever walks, eats and sleeps is a machine with three clips.
/// These are the small things a real animal does for no reason at all: yawn,
/// stretch, scratch, shake himself off. They start on their own when nothing is
/// happening, they run to completion, and they never stack.
void main() {
  DogMotion idleMotion({int frames = 0, BehaviorType behavior = BehaviorType.idle}) {
    final motion = DogMotion(seed: 9);
    for (var frame = 0; frame < frames; frame++) {
      motion.step(1 / 60, behavior: behavior);
    }
    return motion;
  }

  /// Steps until the gesture ends, or 6 seconds pass, and returns the poses.
  List<DogPose> runGesture(DogMotion motion, void Function() start,
      {BehaviorType behavior = BehaviorType.idle}) {
    start();
    final poses = <DogPose>[];
    for (var frame = 0; frame < 360; frame++) {
      motion.step(1 / 60, behavior: behavior);
      poses.add(motion.pose);
      if (motion.currentGesture == PetGesture.none && frame > 2) break;
    }
    return poses;
  }

  group('gesture requests', () {
    test('a dog that has been asked for nothing is not gesturing', () {
      expect(idleMotion(frames: 1).currentGesture, PetGesture.none);
    });

    test('a yawn opens the mouth wide at its peak', () {
      final motion = idleMotion();
      final poses = runGesture(motion, motion.yawn);
      expect(
        poses.map((pose) => pose.mouthOpen).reduce(max),
        greaterThan(0.6),
      );
    });

    test('a yawn shuts the eyes on the way through', () {
      final motion = idleMotion();
      final poses = runGesture(motion, motion.yawn);
      expect(
        poses.map((pose) => pose.eyeOpenness).reduce(min),
        lessThan(0.3),
      );
    });

    test('a scratch lifts a hind leg to the ear and tilts the head', () {
      final motion = idleMotion();
      final poses = runGesture(motion, motion.scratch);
      expect(poses.map((pose) => pose.scratch).reduce(max), greaterThan(0.5));
      expect(
        poses.map((pose) => pose.headTilt.abs()).reduce(max),
        greaterThan(0.1),
      );
    });

    test('a stretch lowers the chest', () {
      final motion = idleMotion();
      final poses = runGesture(motion, motion.stretch);
      expect(poses.map((pose) => pose.stretch).reduce(max), greaterThan(0.5));
    });

    test('a shake-off swings the whole body', () {
      final motion = idleMotion();
      final poses = runGesture(motion, motion.shakeOff);
      expect(poses.map((pose) => pose.shake).reduce(max), greaterThan(0.5));
    });

    test('every gesture finishes by itself and leaves the face clean', () {
      for (final start in <void Function(DogMotion)>[
        (m) => m.yawn(),
        (m) => m.scratch(),
        (m) => m.stretch(),
        (m) => m.shakeOff(),
      ]) {
        final motion = idleMotion();
        final poses = runGesture(motion, () => start(motion));
        expect(motion.currentGesture, PetGesture.none);
        expect(poses.last.scratch, closeTo(0, 0.01));
        expect(poses.last.stretch, closeTo(0, 0.01));
        expect(poses.last.shake, closeTo(0, 0.01));
      }
    });

    test('a second request during a gesture is refused, not queued', () {
      final motion = idleMotion();
      motion.yawn();
      motion.step(1 / 60, behavior: BehaviorType.idle);
      motion.scratch();
      expect(motion.currentGesture, PetGesture.yawn,
          reason: 'a dog cannot scratch and yawn in the same second');
    });
  });

  group('gestures happen on their own', () {
    test('an idle dog does something within half a minute', () {
      final motion = idleMotion();
      var sawGesture = false;
      for (var frame = 0; frame < 1800; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
        if (motion.currentGesture != PetGesture.none) sawGesture = true;
      }
      expect(sawGesture, isTrue,
          reason: 'a pet that never fidgets is a statue');
    });

    test('a sleeping dog does not get up to scratch itself', () {
      final motion = idleMotion();
      for (var frame = 0; frame < 1800; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.sleeping);
        expect(motion.currentGesture, PetGesture.none);
      }
    });

    test('the same seed gestures the same way twice', () {
      List<int> trace(int seed) {
        final motion = DogMotion(seed: seed);
        final seen = <int>[];
        for (var frame = 0; frame < 1800; frame++) {
          motion.step(1 / 60, behavior: BehaviorType.idle);
          if (motion.currentGesture != PetGesture.none) {
            seen.add(motion.currentGesture.index);
          }
        }
        return seen;
      }

      expect(trace(4), trace(4));
    });
  });

  group('gesture channels stay sane', () {
    test('every gesture keeps the pose finite and the channels in range', () {
      for (final gesture in PetGesture.values) {
        if (gesture == PetGesture.none) continue;
        final motion = idleMotion();
        for (var frame = 0; frame < 600; frame++) {
          if (frame == 60) {
            switch (gesture) {
              case PetGesture.yawn:
                motion.yawn();
              case PetGesture.scratch:
                motion.scratch();
              case PetGesture.stretch:
                motion.stretch();
              case PetGesture.shakeOff:
                motion.shakeOff();
              default:
                break;
            }
          }
          motion.step(1 / 60, behavior: BehaviorType.walking);
          final pose = motion.pose;
          expect(pose.isFinite, isTrue, reason: '$gesture produced a NaN');
          expect(pose.scratch, inInclusiveRange(0.0, 1.0));
          expect(pose.stretch, inInclusiveRange(0.0, 1.0));
          expect(pose.shake, inInclusiveRange(0.0, 1.0));
          expect(pose.mouthOpen, inInclusiveRange(0.0, 1.0));
        }
      }
    });
  });
}
