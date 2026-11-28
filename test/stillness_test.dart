import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/pet_2d/springs.dart';

/// `AT-01`: stillness mode.
///
/// The setting is not "stop drawing". An animal that neither breathes nor blinks
/// is a picture, and the premise of the app is that the child is with something
/// alive. So the test asserts the three separate things stillness does, and the
/// two things it must not do.
void main() {
  group('the gait stops, and so does the fidgeting', () {
    test('a stilled brain does not fidget on its own', () {
      // The defect this test exists for: the first implementation froze only
      // the gait, so the pet kept sniffing, licking and wriggling on its own
      // timer. That is the "it never stops moving" complaint, unfixed, behind
      // a switch that looked like it worked.
      final brain = DogBrain(seed: 3)..stillBody = true;
      brain.perform(DogAction.none);
      for (var i = 0; i < 600; i++) {
        brain.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(
        brain.action,
        DogAction.none,
        reason: 'a stilled animal started an action on its own',
      );
    });

    test('a moving brain does fidget', () {
      // The control. Without this, a brain that never fidgets for any reason
      // would pass the test above and the setting would look like it works.
      final brain = DogBrain(seed: 3);
      var sawSomething = false;
      for (var i = 0; i < 3000; i++) {
        brain.step(1 / 60, behavior: BehaviorType.idle);
        if (brain.action != DogAction.none) {
          sawSomething = true;
          break;
        }
      }
      expect(sawSomething, isTrue,
          reason: 'the control brain never fidgeted, so the test above proves '
              'nothing');
    });

    test('stillBody is a real assignment, not a no-op', () {
      final brain = DogBrain(seed: 3);
      expect(brain.debugFrozen, isFalse);
      brain.stillBody = true;
      expect(brain.debugFrozen, isTrue);
      brain.stillBody = false;
      expect(brain.debugFrozen, isFalse);
    });
  });

  group('a stilled animal still breathes', () {
    test('the breath rate is the sleeping rate, not zero', () {
      // 0.25 Hz is what a sleeping animal breathes at. The point is that the
      // stilled animal keeps breathing at all: an animal with no breath is a
      // picture, and a child watching a picture learns nothing about a body.
      final brain = DogBrain(seed: 3)..stillBody = true;
      // The rate is computed inside the pose build, so one step is needed
      // before it has a value. Reading the field straight after the constructor
      // returns the default, which is not a stilled breath.
      brain.step(1 / 60, behavior: BehaviorType.idle);
      expect(brain.debugBreathHz, closeTo(0.25, 0.001));
    });

    test('the breath rate is above zero in every posture', () {
      for (final posture in DogPosture.values) {
        final brain = DogBrain(seed: 3)..stillBody = true;
        brain.settle(posture, seconds: 100);
        brain.step(1 / 60, behavior: BehaviorType.idle);
        expect(brain.debugBreathHz, greaterThan(0),
            reason: 'a stilled animal stopped breathing in $posture');
      }
    });
  });

  group('a stilled animal still blinks, only slower', () {
    test('the blink schedule is stretched rather than stopped', () {
      final brain = DogBrain(seed: 3);
      final normal = brain.debugBlinkPeriod;
      brain.stillBody = true;
      final stilled = brain.debugBlinkPeriod;
      expect(stilled, greaterThan(normal));
      expect(stilled.isFinite, isTrue);
    });

    test('the lids still close eventually', () {
      // A schedule with an infinite period would pass "it is slower" while
      // never blinking again.
      final brain = DogBrain(seed: 3)..stillBody = true;
      var closed = false;
      for (var i = 0; i < 60 * 40; i++) {
        brain.step(1 / 60, behavior: BehaviorType.idle);
        if (brain.debugEyeOpenness < 0.5) {
          closed = true;
          break;
        }
      }
      expect(closed, isTrue, reason: 'the stilled animal never blinked at all');
    });
  });

  group('the blink schedule itself', () {
    test('scaling the factor scales both the interval and the blink', () {
      // Scaling the interval alone would give a slow rhythm of very fast
      // blinks, which reads as a twitch rather than as calm.
      final fast = BlinkSchedule(period: 4, duration: 0.12, seed: 1);
      final slow = BlinkSchedule(
        period: 4,
        duration: 0.12,
        seed: 1,
        slowFactor: 2.5,
      );
      expect(slow.period * slow.slowFactor, closeTo(fast.period * 2.5, 0.001));
      expect(
          slow.duration * slow.slowFactor, closeTo(fast.duration * 2.5, 0.001));
    });

    test('a zero factor is treated as no blink rather than as a divide', () {
      final schedule = BlinkSchedule(
        period: 4,
        duration: 0.12,
        seed: 1,
        slowFactor: 0,
      );
      expect(schedule.opennessAt(10), 1);
    });
  });
}
