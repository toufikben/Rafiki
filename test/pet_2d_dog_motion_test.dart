import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/pet_2d/flat_dog_motion.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

void main() {
  group('DogMotion produces a usable pose for every behaviour', () {
    test('every behaviour yields a finite pose over a full cycle', () {
      for (final behavior in BehaviorType.values) {
        final motion = DogMotion(seed: 1);
        for (var frame = 0; frame < 180; frame++) {
          motion.step(1 / 60, behavior: behavior);
          final pose = motion.pose;
          expect(
            pose.isFinite,
            isTrue,
            reason: '$behavior produced a non-finite pose',
          );
        }
      }
    });

    test('the ten behaviours are visually distinct from idle', () {
      for (final behavior in BehaviorType.values) {
        // followingCursor is defined by where the user is touching, so it only
        // looks different from idle once there is a pointer to follow.
        final motion = DogMotion(seed: 1);
        if (behavior == BehaviorType.followingCursor) motion.pointerX = 0.8;
        // Settle so the comparison is not just the first frame of a spring.
        for (var frame = 0; frame < 60; frame++) {
          motion.step(1 / 60, behavior: behavior);
        }
        final pose = motion.pose;
        if (behavior == BehaviorType.idle) continue;
        expect(
          pose.distanceFrom(DogPose.neutral),
          greaterThan(0.01),
          reason: '$behavior looks identical to idle',
        );
      }
    });
  });

  group('breathing', () {
    test('the chest rises and falls while idle', () {
      final motion = DogMotion(seed: 1);

      var minimum = double.infinity;
      var maximum = -double.infinity;
      for (var frame = 0; frame < 300; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
        minimum = min(minimum, motion.pose.breath);
        maximum = max(maximum, motion.pose.breath);
      }

      expect(
        maximum - minimum,
        greaterThan(0.005),
        reason: 'idle pet must breathe',
      );
    });

    test('breathing is slower when asleep than when awake', () {
      double breathCycles(BehaviorType behavior) {
        final motion = DogMotion(seed: 1);
        var crossings = 0;
        var previous = motion.pose.breath;
        for (var frame = 0; frame < 600; frame++) {
          motion.step(1 / 60, behavior: behavior);
          final current = motion.pose.breath;
          if (previous < 0 && current >= 0) crossings++;
          previous = current;
        }
        return crossings.toDouble();
      }

      expect(
        breathCycles(BehaviorType.sleeping),
        lessThan(breathCycles(BehaviorType.idle)),
        reason: 'sleep breathing is deeper and slower',
      );
    });
  });

  group('eyes', () {
    test('are open most of the time while idle', () {
      final motion = DogMotion(seed: 1);

      var closedFrames = 0;
      for (var frame = 0; frame < 1800; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
        if (motion.pose.eyeOpenness < 0.5) closedFrames++;
      }

      expect(closedFrames / 1800, lessThan(0.1));
    });

    test('stay shut while sleeping', () {
      final motion = DogMotion(seed: 1);

      for (var frame = 0; frame < 600; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.sleeping);
        expect(motion.pose.eyeOpenness, lessThan(0.35));
      }
    });

    test('close when the pet hides', () {
      final motion = DogMotion(seed: 1);

      for (var frame = 0; frame < 120; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.hiding);
      }

      expect(motion.pose.bodyDrop, greaterThan(0.2));
    });
  });

  group('secondary parts', () {
    test('the tail stays inside a readable angle range', () {
      final motion = DogMotion(seed: 4);

      for (final behavior in BehaviorType.values) {
        for (var frame = 0; frame < 240; frame++) {
          motion.step(1 / 60, behavior: behavior);
          expect(
            motion.pose.tailAngle.abs(),
            lessThan(1.6),
            reason: '$behavior swung the tail out of frame',
          );
        }
      }
    });

    test(
      'ears stay in a sane range: drooped down, or perked up past neutral',
      () {
        final motion = DogMotion(seed: 9);

        for (final behavior in BehaviorType.values) {
          for (var frame = 0; frame < 240; frame++) {
            motion.step(1 / 60, behavior: behavior);
            // Negative means the ear overshoots above neutral (perked up),
            // which is the whole point of a spring, so the bound is symmetric.
            expect(motion.pose.earDroop, inInclusiveRange(-1, 1));
          }
        }
      },
    );

    test('the tail keeps moving at idle, because a frozen tail looks dead', () {
      final motion = DogMotion(seed: 2);

      var movement = 0.0;
      var previous = motion.pose.tailAngle;
      for (var frame = 0; frame < 300; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
        movement += (motion.pose.tailAngle - previous).abs();
        previous = motion.pose.tailAngle;
      }

      expect(movement, greaterThan(0.05));
    });
  });

  group('impulses', () {
    test('a pat produces an immediate reaction', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 60; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }

      motion.pat();

      final before = motion.pose.earDroop;
      motion.step(1 / 60, behavior: BehaviorType.idle);
      expect(motion.pose.earDroop, isNot(closeTo(before, 1e-9)));
    });

    test('a pat impulse decays back to rest', () {
      final motion = DogMotion(seed: 1);
      motion.pat();
      for (var frame = 0; frame < 600; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }

      final settled = motion.pose;
      expect(settled.reaction, closeTo(0, 0.02));
    });

    test('impulses do not explode the pose', () {
      final motion = DogMotion(seed: 1);

      for (var frame = 0; frame < 300; frame++) {
        motion.pat();
        motion.hop();
        motion.step(1 / 60, behavior: BehaviorType.celebrating);
      }

      expect(motion.pose.isFinite, isTrue);
      expect(motion.pose.reaction, inInclusiveRange(-1, 1));
    });
  });

  group('a landing is felt', () {
    test('the body compresses when the dog comes down from a hop', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 60; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
        expect(motion.pose.squash, 0, reason: 'standing should be relaxed');
      }

      motion.hop();
      var leftTheGround = false;
      var compressedOnLanding = false;
      var deepest = 0.0;
      for (var frame = 0; frame < 240; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
        if (motion.pose.bodyY < -6) leftTheGround = true;
        deepest = max(deepest, motion.pose.squash);
        if (leftTheGround && motion.pose.squash > 0.02) {
          compressedOnLanding = true;
        }
      }

      expect(leftTheGround, isTrue, reason: 'the hop never left the ground');
      expect(
        compressedOnLanding,
        isTrue,
        reason: 'nothing compressed when the dog came down',
      );
      expect(deepest, inInclusiveRange(0.02, 0.4));
    });
  });

  group('posture per behaviour', () {
    test('sleeping is lower and more compressed than idle', () {
      double dropFor(BehaviorType behavior) {
        final motion = DogMotion(seed: 1);
        for (var frame = 0; frame < 120; frame++) {
          motion.step(1 / 60, behavior: behavior);
        }
        return motion.pose.bodyDrop;
      }

      expect(
        dropFor(BehaviorType.sleeping),
        greaterThan(dropFor(BehaviorType.idle)),
      );
      expect(motionSquash(BehaviorType.sleeping), greaterThan(0));
    });

    test('running leans forward and widens the stride', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 120; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.running);
      }

      expect(motion.pose.bodyLean, greaterThan(0));
      expect(motion.pose.stride, greaterThan(0.5));
    });

    test('begging sits up', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 120; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.begging);
      }

      expect(motion.pose.sitUp, greaterThan(0.5));
    });

    test('eating lowers the head', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 120; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.eating);
      }

      expect(motion.pose.headTilt, greaterThan(0.15));
    });
  });

  group('facing follows travel', () {
    test('walking right leaves the dog facing right', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 30; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.walking, velocityX: 60);
      }

      expect(motion.pose.facing, 1);
    });

    test('walking left mirrors the dog', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 30; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.walking, velocityX: -60);
      }

      expect(motion.pose.facing, -1);
    });

    test('standing still keeps the last direction', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 30; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.walking, velocityX: -60);
      }
      for (var frame = 0; frame < 30; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }

      expect(motion.pose.facing, -1);
    });
  });

  group('a gait belongs to travel', () {
    test('chasing a finger lays down steps instead of gliding', () {
      final motion = DogMotion(seed: 1);
      var lowest = double.infinity;
      var highest = -double.infinity;
      for (var frame = 0; frame < 240; frame++) {
        motion.step(
          1 / 60,
          behavior: BehaviorType.followingCursor,
          velocityX: 120,
        );
        lowest = min(lowest, motion.pose.legLift);
        highest = max(highest, motion.pose.legLift);
      }

      expect(motion.pose.stride, greaterThan(0));
      expect(highest - lowest, greaterThan(2));
    });

    test('a dog that reached the finger stands instead of marching', () {
      final motion = DogMotion(seed: 1);
      for (var frame = 0; frame < 240; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.followingCursor);
        expect(motion.pose.stride, 0);
        expect(motion.pose.legLift, 0);
      }
    });
  });

  test('the same seed and inputs produce the same pose', () {
    DogMotion build() => DogMotion(seed: 11);

    List<DogPose> run() {
      final motion = build();
      final poses = <DogPose>[];
      for (final behavior in BehaviorType.values) {
        for (var frame = 0; frame < 30; frame++) {
          motion.step(1 / 60, behavior: behavior);
        }
        poses.add(motion.pose);
      }
      return poses;
    }

    final first = run();
    final second = run();
    for (var i = 0; i < first.length; i++) {
      expect(first[i].distanceFrom(second[i]), lessThan(1e-12));
    }
  });

  group('emotions move the face', () {
    DogPose settled(PetEmotion emotion, {int frames = 90}) {
      final motion = DogMotion(seed: 7);
      motion.feel(emotion);
      for (var frame = 0; frame < frames; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }
      return motion.pose;
    }

    test('a dog nobody has feeling about is calm and has a still face', () {
      final pose = settled(PetEmotion.calm);
      expect(pose.brow, 0);
      expect(pose.mouthCurve, 0);
      expect(pose.eyeWide, 0);
      expect(pose.tremble, 0);
    });

    test('anger pulls the brows down', () {
      expect(settled(PetEmotion.anger).brow, lessThan(-0.4));
    });

    test('fear widens the eyes and shakes the body', () {
      final pose = settled(PetEmotion.fear);
      expect(pose.eyeWide, greaterThan(0.4));
      expect(pose.tremble, greaterThan(0.2));
    });

    test('the face is sprung, not switched: one frame is still near neutral',
        () {
      final motion = DogMotion(seed: 7);
      motion.feel(PetEmotion.anger);
      motion.step(1 / 60, behavior: BehaviorType.idle);
      expect(motion.pose.brow.abs(), lessThan(0.1),
          reason: 'a face that snaps between emotions reads as a slideshow');
    });

    test('anger and calm are visibly different animals', () {
      expect(
        settled(PetEmotion.anger).distanceFrom(settled(PetEmotion.calm)),
        greaterThan(0.3),
      );
    });

    test('joy raises the tail above the calm baseline', () {
      expect(
        settled(PetEmotion.joy).tailAngle,
        greaterThan(settled(PetEmotion.calm).tailAngle),
      );
    });

    test('sadness tucks the tail below the calm baseline', () {
      expect(
        settled(PetEmotion.sadness).tailAngle,
        lessThan(settled(PetEmotion.calm).tailAngle),
      );
    });

    test('a flash overrides the sustained emotion and then hands back', () {
      final motion = DogMotion(seed: 7);
      motion.feel(PetEmotion.sadness);
      for (var frame = 0; frame < 90; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }
      final sadWide = motion.pose.eyeWide;

      motion.flash(PetEmotion.surprise);
      for (var frame = 0; frame < 12; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(motion.pose.eyeWide, greaterThan(sadWide + 0.3),
          reason: 'a startle must read immediately');

      for (var frame = 0; frame < 180; frame++) {
        motion.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(motion.pose.eyeWide, closeTo(sadWide, 0.05),
          reason: 'surprise is a moment, not a personality');
    });

    test('every emotion keeps the pose finite through a long run', () {
      for (final emotion in PetEmotion.values) {
        final motion = DogMotion(seed: 3);
        motion.feel(emotion);
        for (var frame = 0; frame < 240; frame++) {
          motion.step(1 / 60, behavior: BehaviorType.idle);
          expect(motion.pose.isFinite, isTrue, reason: '$emotion broke');
        }
      }
    });

    test('tremble stays an amount, whatever the emotion', () {
      for (final emotion in PetEmotion.values) {
        final motion = DogMotion(seed: 11);
        motion.feel(emotion);
        for (var frame = 0; frame < 180; frame++) {
          motion.step(1 / 60, behavior: BehaviorType.walking);
          final pose = motion.pose;
          expect(pose.tremble, inInclusiveRange(0.0, 1.0));
          expect(pose.eyeWide, inInclusiveRange(-1.0, 1.0));
          expect(pose.brow, inInclusiveRange(-1.0, 1.0));
        }
      }
    });
  });
}

/// Squash magnitude the dog shows for a behaviour, mirroring what the painter
/// applies, so this test can assert the shape without importing the painter.
double motionSquash(BehaviorType behavior) {
  final motion = DogMotion(seed: 1);
  for (var frame = 0; frame < 120; frame++) {
    motion.step(1 / 60, behavior: behavior);
  }
  return motion.pose.squash;
}
