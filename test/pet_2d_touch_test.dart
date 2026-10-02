import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/pet_2d/flat_dog_motion.dart';
import 'package:rafiq/render/pet_2d/flat_pet_layout.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';
import 'package:rafiq/render/pet_2d/pet_touch_response.dart';

void main() {
  late DogMotion motion;
  late PetTouchResponse touch;

  setUp(() {
    motion = DogMotion(seed: 1);
    touch = PetTouchResponse(motion: motion);
    for (var frame = 0; frame < 30; frame++) {
      motion.step(1 / 60, behavior: BehaviorType.idle);
    }
  });

  void settle({int frames = 30, BehaviorType behavior = BehaviorType.idle}) {
    for (var i = 0; i < frames; i++) {
      motion.step(1 / 60, behavior: behavior);
      touch.step(1 / 60);
    }
  }

  group('coordinate mapping', () {
    // A pet that roams cannot be mapped through a fixed viewport centre: the
    // hand has to be described relative to where the pet actually stands.
    FlatPetLayout layoutAt(double worldX) => FlatPetLayout(
          viewport: const Size(400, 800),
          world: Offset(worldX, 0.5),
        );

    test('maps a touch relative to the pet, not the viewport centre', () {
      final layout = layoutAt(0.2);
      final local = touch.viewportToLocal(layout.feet, layout);

      expect(local.dx, closeTo(0, 1), reason: 'on the pet, horizontally centred');
      expect(local.dy, closeTo(0, 1), reason: 'on the ground line');
    });

    test('a hand above the pet is positive y', () {
      final layout = layoutAt(0.5);
      final local = touch.viewportToLocal(
        Offset(layout.feet.dx, layout.feet.dy - 100),
        layout,
      );

      expect(local.dy, greaterThan(0));
    });

    test('the same screen point is a different place for a moving pet', () {
      const point = Offset(200, 600);
      final nearLeft = touch.viewportToLocal(point, layoutAt(0.1));
      final nearRight = touch.viewportToLocal(point, layoutAt(0.9));

      expect(
        (nearLeft.dx - nearRight.dx).abs(),
        greaterThan(100),
        reason: 'the pet moved, so the hand moved relative to it',
      );
    });

    test('a local point maps back to the viewport', () {
      // Particles live in the pet's local space but must be drawn on screen,
      // so the mapping has to survive a round trip.
      final layout = layoutAt(0.3);
      const local = Offset(20, 50);
      final out = touch.localToViewport(local, layout);
      final back = touch.viewportToLocal(out, layout);

      expect(back.dx, closeTo(local.dx, 0.5));
      expect(back.dy, closeTo(local.dy, 0.5));
    });
  });

  group('hover', () {
    test('makes the dog look at the hand', () {
      touch.hover(const Offset(120, 60));
      motion.step(1 / 60, behavior: BehaviorType.idle);

      expect(motion.pose.gazeX, greaterThan(0));
    });

    test('a hand on the other side flips the gaze', () {
      touch.hover(const Offset(-120, 60));
      motion.step(1 / 60, behavior: BehaviorType.idle);

      expect(motion.pose.gazeX, lessThan(0));
    });

    test('notices the hand without behaving like a full pat', () {
      final before = motion.pose.earDroop;
      touch.hover(const Offset(40, 20));
      motion.step(1 / 60, behavior: BehaviorType.idle);

      expect(
        (motion.pose.earDroop - before).abs(),
        lessThan(1.0),
        reason: 'hovering must be a smaller reaction than a pat',
      );
    });
  });

  group('drag', () {
    test('pushes the body in the drag direction', () {
      touch.beginTouch(const Offset(0, 0));
      touch.updateTouch(const Offset(40, 0), 1 / 60);
      motion.step(1 / 60, behavior: BehaviorType.idle);

      expect(motion.pose.bodyX, greaterThan(0));
    });

    test('the opposite direction pushes the other way', () {
      touch.beginTouch(const Offset(0, 0));
      touch.updateTouch(const Offset(-40, 0), 1 / 60);
      motion.step(1 / 60, behavior: BehaviorType.idle);

      expect(motion.pose.bodyX, lessThan(0));
    });

    test('returns to rest after the hand is gone', () {
      touch.beginTouch(const Offset(0, 0));
      touch.updateTouch(const Offset(40, 0), 1 / 60);
      touch.endTouch();
      settle(frames: 240);

      expect(motion.pose.bodyX.abs(), lessThan(1.0));
    });

    test('a long slow drag does not read as a flick', () {
      touch.beginTouch(const Offset(0, 0));
      // 200 px over a third of a second is a drag, not a swipe.
      touch.updateTouch(const Offset(200, 0), 0.33);

      expect(touch.particles, hasLength(0), reason: 'a drag is not a spark');
    });
  });

  group('flick', () {
    test('a fast swipe pins the ears and tucks the tail', () {
      touch.beginTouch(const Offset(0, 0));
      touch.updateTouch(const Offset(120, 0), 1 / 60);
      settle(frames: 3);

      expect(motion.pose.earDroop, greaterThan(0),
          reason: 'a flick should flatten the ears, not perk them');
      expect(touch.particles, isNotEmpty, reason: 'a flick should spark');
    });

    test('the opposite flick flips the reaction', () {
      touch.beginTouch(const Offset(0, 0));
      touch.updateTouch(const Offset(-120, 0), 1 / 60);
      settle(frames: 3);

      expect(motion.pose.earDroop, lessThan(0));
    });
  });

  group('stroke', () {
    test('a completed stroke produces a pat and a heart burst', () {
      touch.beginTouch(const Offset(0, 0));
      touch.updateTouch(const Offset(6, 0), 1 / 30);
      touch.endTouch();

      expect(touch.particles, isNotEmpty);
    });

    test('a sleeping pet is woken rather than patted', () {
      for (var i = 0; i < 60; i++) {
        motion.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      expect(touch.isAsleep, isTrue);

      touch.beginTouch(const Offset(0, 0));
      touch.endTouch();
      motion.step(1 / 60, behavior: BehaviorType.sleeping);

      expect(motion.pose.bodyY, lessThan(0),
          reason: 'waking should lift the body off the floor');
    });

    test('a stroke with no contact does nothing', () {
      touch.endTouch();

      expect(touch.particles, isEmpty);
    });
  });

  group('particles', () {
    test('die off instead of accumulating forever', () {
      touch.beginTouch(const Offset(0, 0));
      touch.endTouch();
      expect(touch.particles, isNotEmpty);

      for (var i = 0; i < 300; i++) {
        touch.step(1 / 60);
      }

      expect(touch.particles, isEmpty);
    });

    test('arc upward rather than falling straight down', () {
      touch.beginTouch(const Offset(0, 0));
      touch.endTouch();
      final start = touch.particles.first.origin;
      final startY = start.dy;

      for (var i = 0; i < 12; i++) {
        touch.step(1 / 60);
      }

      // +y is up in the pet's local space, and every spark is launched with an
      // upward bias, so the first frames must gain height before gravity wins.
      expect(
        touch.particles.first.origin.dy,
        greaterThan(startY),
        reason: 'a spark should rise first',
      );
    });

    test('a frantic user cannot flood the frame budget', () {
      for (var i = 0; i < 200; i++) {
        touch.beginTouch(const Offset(0, 0));
        touch.updateTouch(Offset(i.isEven ? 120 : -120, 0), 1 / 60);
        touch.endTouch();
      }

      expect(touch.particles.length, lessThanOrEqualTo(64));
    });
  });

  group('robustness', () {
    test('a move without a preceding touch does not throw', () {
      touch.updateTouch(const Offset(10, 10), 1 / 60);
      motion.step(1 / 60, behavior: BehaviorType.idle);

      expect(motion.pose.isFinite, isTrue);
    });

    test('the pose stays finite through a hostile input storm', () {
      touch.beginTouch(const Offset(0, 0));
      for (var i = 0; i < 600; i++) {
        touch.updateTouch(
          Offset((i * 37 % 400).toDouble(), (i * 53 % 200).toDouble()),
          1 / 60,
        );
        if (i % 30 == 0) touch.endTouch();
        if (i % 30 == 0) touch.beginTouch(const Offset(0, 0));
        motion.step(1 / 60, behavior: BehaviorType.idle);
        touch.step(1 / 60);
        expect(motion.pose.isFinite, isTrue, reason: 'blew up at frame $i');
      }
    });
  });

  group('touch has feelings', () {
    test('a pet nobody is touching feels nothing in particular', () {
      settle();
      expect(motion.emotion, PetEmotion.calm);
    });

    test('a finished stroke is delightful', () {
      touch.beginTouch(const Offset(10, 20));
      touch.updateTouch(const Offset(14, 22), 1 / 60);
      touch.endTouch();
      expect(motion.emotion, PetEmotion.joy);
    });

    test('patting and patting and patting turns delight into temper', () {
      for (var i = 0; i < 4; i++) {
        touch.beginTouch(const Offset(10, 20));
        touch.endTouch();
        settle(frames: 2);
      }
      expect(motion.emotion, PetEmotion.anger,
          reason: 'the fourth pat is not being received as a kindness');
    });

    test('a fast swipe startles rather than pleases', () {
      touch.beginTouch(const Offset(0, 10));
      touch.updateTouch(const Offset(60, 10), 1 / 60);
      expect(motion.emotion, PetEmotion.surprise);
    });

    test('waking a sleeping dog is not welcome', () {
      for (var i = 0; i < 30; i++) {
        motion.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      touch.beginTouch(const Offset(5, 5));
      touch.endTouch();
      expect(motion.emotion, PetEmotion.anger);
    });

    test('the feeling from a touch fades back to whatever the pet lives with',
        () {
      touch.beginTouch(const Offset(10, 20));
      touch.endTouch();
      settle(frames: 240);
      expect(motion.emotion, PetEmotion.calm);
    });
  });
}
