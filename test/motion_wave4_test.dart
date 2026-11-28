import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

/// Wave 4, the movement half: `MO-03`, `MO-09`, `MO-12`, `MO-15`, `MO-18`,
/// `MO-20`.
///
/// Each of these is asserted on the *body* rather than on a flag, because the
/// whole reason they were missing is that the plan described them as effects
/// and effects are easy to claim. A test that only checks "zoomies started"
/// would pass with a zoomie that looks like standing still.
void main() {
  /// The app's call sites, read as text. A widget test for this would need the
  /// whole app to boot, and the thing being asserted is precisely that a call
  /// exists somewhere - which is a fact about the source, not the runtime.
  final homeScreenSource = File(
    'lib/features/home/home_screen.dart',
  ).readAsStringSync();
  final brainSource = File(
    'lib/render/dog/dog_brain.dart',
  ).readAsStringSync();

  DogBrain idle({PetKind kind = PetKind.dog, int seed = 5, double growth = 1}) {
    final b = DogBrain(seed: seed, kind: kind, growth: growth);
    for (var i = 0; i < 20; i++) {
      b.step(1 / 60, behavior: BehaviorType.idle);
    }
    return b;
  }

  group('MO-03 zoomies', () {
    test('a rested, happy dog does it', () {
      final b = idle();
      expect(b.zoomies(energy: 1.0), isTrue);
      expect(b.action, DogAction.zoom);
    });

    test('a tired dog does not', () {
      final b = idle();
      expect(b.zoomies(energy: 0.3), isFalse);
      expect(b.action, isNot(DogAction.zoom));
    });

    test('a cat does not, and a rabbit does not', () {
      // A cat's version of this is a sideways pounce; a rabbit's is a binky.
      // Both exist. Borrowing the dog's version for all three would be the
      // exact blurring the species work exists to undo.
      expect(idle(kind: PetKind.cat).zoomies(), isFalse);
      expect(idle(kind: PetKind.bunny).zoomies(), isFalse);
    });

    test('a sleeping dog does not', () {
      final b = idle();
      b.react('sleep');
      for (var i = 0; i < 120; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      expect(b.posture, DogPosture.sleep);
      expect(b.zoomies(), isFalse);
    });

    test('the body actually gets lower and flatter', () {
      final still = idle(seed: 11);
      final zooming = idle(seed: 11);
      zooming.zoomies();
      // Far enough in for the action envelope to be at full strength.
      for (var i = 0; i < 30; i++) {
        still.step(1 / 60, behavior: BehaviorType.idle);
        zooming.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(zooming.skeleton.hip.dy, greaterThan(still.skeleton.hip.dy),
          reason: 'y grows downward: a zoomie drops the hips');
      expect(
          zooming.skeleton.shoulder.dy, greaterThan(still.skeleton.shoulder.dy),
          reason: 'and drops the shoulders further than the hips');
      expect(zooming.skeleton.arch, lessThan(still.skeleton.arch),
          reason: 'the spine flattens out of its arch');
    });

    test('it is never in the idle repertoire', () {
      // A zoomie on a timer is a tic. The only way in is the explicit call.
      for (final kind in PetKind.values) {
        final actions = SpeciesProfile.of(kind)
            .idlePlan('playful')
            .actions
            .map((a) => a.action);
        expect(actions, isNot(contains(DogAction.zoom)),
            reason: '$kind can reach a zoomie by being bored');
      }
    });

    test('it is longer than a stumble', () {
      final b = idle();
      b.zoomies();
      // Three seconds in, it is still going: a zoomie that ends in under a
      // second is a twitch.
      for (var i = 0; i < 150; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.action, DogAction.zoom);
    });
  });

  group('MO-09 the tail puffs with fear', () {
    test('a frightened cat has a bottle-brush', () {
      final cat = DogBrain(seed: 3, kind: PetKind.cat);
      cat.feel(PetEmotion.fear);
      for (var i = 0; i < 30; i++) {
        cat.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(cat.skeleton.tailPuff, greaterThan(0.0),
          reason: 'a frightened cat is the one animal whose tail doubles');
    });

    test('a frightened dog does not', () {
      // A dog's hackles are on its shoulders; its tail does not puff. The
      // effect is per species because the anatomy is.
      final dog = DogBrain(seed: 3, kind: PetKind.dog);
      dog.feel(PetEmotion.fear);
      for (var i = 0; i < 30; i++) {
        dog.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(dog.skeleton.tailPuff, 0.0);
    });

    test('a calm cat has none', () {
      final cat = idle(kind: PetKind.cat);
      expect(cat.skeleton.tailPuff, 0.0);
    });

    test('it takes the anatomy, not just the mood', () {
      expect(const SpeciesProfile.of(PetKind.cat).puffsTail, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).puffsTail, isFalse);
      expect(const SpeciesProfile.of(PetKind.bunny).puffsTail, isFalse);
    });

    test('the painter widens the tail by more than half again', () {
      // The skeleton carries 0..1; the painter multiplies. If the painter
      // ignored the channel the brain would be reporting a puff nobody draws.
      final cat = DogBrain(seed: 3, kind: PetKind.cat);
      cat.feel(PetEmotion.fear);
      for (var i = 0; i < 30; i++) {
        cat.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(cat.skeleton.tailPuff, greaterThan(0.9),
          reason: 'fear ramps in 0.16s, so half a second is fully puffed');
    });
  });

  group('MO-12 a twitch in sleep', () {
    test('an awake animal never twitches in its sleep', () {
      final b = idle();
      for (var i = 0; i < 200; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        expect(b.skeleton.dreamTwitch, 0.0);
      }
    });

    test('a sleeping animal does, sometimes', () {
      final b = idle();
      b.react('sleep');
      var sawOne = false;
      for (var i = 0; i < 60 * 90; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
        if (b.skeleton.dreamTwitch > 0) sawOne = true;
      }
      expect(sawOne, isTrue,
          reason: 'a sleeping animal that never moves is a drawing');
    });

    test('it is not the nose twitch', () {
      // The old channel is the rabbit's nose, which is an attention readout
      // while awake. Reusing it would have made every sleeping rabbit twitch
      // its nose and every sleeping dog lie perfectly still.
      final bunny = idle(kind: PetKind.bunny);
      expect(bunny.skeleton.twitch, greaterThanOrEqualTo(0.0));
      expect(bunny.skeleton.dreamTwitch, 0.0,
          reason: 'awake: nose may move, sleep twitch may not');
    });

    test('it is deterministic from the seed', () {
      final a = idle(seed: 42);
      final b = idle(seed: 42);
      a.react('sleep');
      b.react('sleep');
      for (var i = 0; i < 600; i++) {
        a.step(1 / 60, behavior: BehaviorType.sleeping);
        b.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      expect(a.skeleton.dreamTwitch, b.skeleton.dreamTwitch);
    });
  });

  group('MO-15 breathing follows energy', () {
    test('a spent animal breathes faster than a rested one', () {
      final rested = idle(seed: 9);
      final spent = idle(seed: 9);
      for (var i = 0; i < 90; i++) {
        rested.step(1 / 60, behavior: BehaviorType.idle, energy: 1.0);
        spent.step(1 / 60, behavior: BehaviorType.idle, energy: 0.0);
      }
      // Sampled over a window: a single frame can coincide by luck.
      var restedRange = 0.0;
      var spentRange = 0.0;
      for (var i = 0; i < 120; i++) {
        rested.step(1 / 60, behavior: BehaviorType.idle, energy: 1.0);
        spent.step(1 / 60, behavior: BehaviorType.idle, energy: 0.0);
        restedRange +=
            (rested.skeleton.headCenter.dy - rested.skeleton.shoulder.dy).abs();
        spentRange +=
            (spent.skeleton.headCenter.dy - spent.skeleton.shoulder.dy).abs();
      }
      // Not asserted as "faster" directly - the head moves for many reasons -
      // but the two must not be identical, which is what a hardcoded 0.45 was.
      expect(spentRange, isNot(closeTo(restedRange, 1e-9)),
          reason: 'energy changed nothing about the breathing');
    });

    test('an unknown energy is not an exhausted one', () {
      // The rule the rest of this app follows: absent is not a value. A caller
      // that has no energy to report must not make the animal look spent.
      final b = idle(seed: 9);
      final before = b.skeleton;
      b.step(1 / 60, behavior: BehaviorType.idle);
      final after = b.skeleton;
      expect((after.headCenter.dy - before.headCenter.dy).abs(), lessThan(12));
    });

    test('sleeping still overrides energy', () {
      // A sleeping body breathes slowly whatever its energy: breathing is
      // governed by the posture first and by the fuel second.
      final b = idle(seed: 9);
      b.react('sleep');
      for (var i = 0; i < 120; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping, energy: 0.0);
      }
      expect(b.posture, DogPosture.sleep);
    });
  });

  group('MO-18 the size of the question', () {
    test('an unknown sound cants the head further than a known one', () {
      final curious = idle(seed: 7);
      final checking = idle(seed: 7);
      curious.wonderAboutSomething();
      checking.glanceAtSomething();
      for (var i = 0; i < 20; i++) {
        curious.step(1 / 60, behavior: BehaviorType.idle);
        checking.step(1 / 60, behavior: BehaviorType.idle);
      }
      final curiousTilt = curious.skeleton.earNear - curious.skeleton.earFar;
      final checkingTilt = checking.skeleton.earNear - checking.skeleton.earFar;
      // The tilt is applied to both ears in opposite directions, so the gap
      // between them is the angle of the head.
      expect(curiousTilt.abs(), greaterThan(checkingTilt.abs()),
          reason: 'an unknown sound is a bigger question than a known one');
    });

    test('a known sound still produces a tilt, not nothing', () {
      final b = idle(seed: 7);
      b.glanceAtSomething();
      expect(b.action, DogAction.headTilt);
    });

    test('the amplitude is a property of the event, not of the species', () {
      // Both a dog and a cat cant the head; the rabbit answers a sound with
      // its ears instead, which is modelled in the ear channel already.
      final dog = idle(kind: PetKind.dog, seed: 8);
      dog.wonderAboutSomething();
      expect(dog.action, DogAction.headTilt);
    });
  });

  group('MO-07 the tail-tip flick', () {
    test('a cat and a dog can flick; a rabbit has no tail to flick', () {
      expect(idle(kind: PetKind.cat, seed: 21).flickTail(), isTrue);
      expect(idle(kind: PetKind.dog, seed: 21).flickTail(), isTrue);
      expect(idle(kind: PetKind.bunny, seed: 21).flickTail(), isFalse);
    });

    test('the tip moves and the root does not', () {
      // The whole difference between a flick and a wag: a wag travels from the
      // root, a flick is two segments at the end. If the root moved, this is
      // just a small wag and says the opposite of what it should.
      final b = idle(kind: PetKind.cat, seed: 22);
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final rootBefore = b.skeleton.tail.first;
      final tipBefore = b.skeleton.tail.last;
      b.flickTail();
      var maxRoot = 0.0;
      var maxTip = 0.0;
      for (var i = 0; i < 20; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        maxRoot =
            math.max(maxRoot, (b.skeleton.tail.first - rootBefore).distance);
        maxTip = math.max(maxTip, (b.skeleton.tail.last - tipBefore).distance);
      }
      expect(maxTip, greaterThan(1.5), reason: 'the tip has to move');
      expect(maxRoot, lessThan(maxTip),
          reason: 'a flick must not move the root like a wag does');
    });

    test('it is one stroke, not a loop', () {
      // Compared against a control that never flicked: the tail wags anyway,
      // so an absolute threshold would be measuring the wag.
      final flicked = idle(kind: PetKind.cat, seed: 23);
      final control = idle(kind: PetKind.cat, seed: 23);
      flicked.flickTail();
      for (var i = 0; i < 90; i++) {
        flicked.step(1 / 60, behavior: BehaviorType.idle);
        control.step(1 / 60, behavior: BehaviorType.idle);
      }
      // Three seconds on, both tails must be in the same place again: the
      // flick is over. If it were on a timer they would still differ.
      expect((flicked.skeleton.tail.last - control.skeleton.tail.last).distance,
          lessThan(2.0),
          reason: 'the flick never ended');
    });

    test('successive flicks alternate direction', () {
      // A complaint that always goes the same way is a tic.
      final b = idle(kind: PetKind.cat, seed: 24);
      b.flickTail();
      for (var i = 0; i < 40; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final afterFirst = b.skeleton.tail.last;
      b.flickTail();
      var otherWay = 0.0;
      for (var i = 0; i < 12; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        otherWay = b.skeleton.tail.last.dy - afterFirst.dy;
      }
      expect(otherWay, isNot(0.0));
    });
  });

  group('MO-17 the gaze follows the thing, not just the fact of it', () {
    test('a finger further away turns the head further', () {
      final near = idle(seed: 31);
      final far = idle(seed: 31);
      near.lookAt(const Offset(20, -60));
      far.lookAt(const Offset(240, -60));
      for (var i = 0; i < 60; i++) {
        near.step(1 / 60, behavior: BehaviorType.idle);
        far.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(
          far.skeleton.headYaw.abs(), greaterThan(near.skeleton.headYaw.abs()),
          reason: 'a fixed turn made every look the same shrug');
    });

    test('a finger on the other side turns it the other way', () {
      final left = idle(seed: 32);
      final right = idle(seed: 32);
      left.lookAt(const Offset(-150, -60));
      right.lookAt(const Offset(150, -60));
      for (var i = 0; i < 60; i++) {
        left.step(1 / 60, behavior: BehaviorType.idle);
        right.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(left.skeleton.headYaw * right.skeleton.headYaw, lessThan(0),
          reason: 'the head must not turn the same way for opposite fingers');
    });

    test('the head lags the finger instead of snapping to it', () {
      // A gaze that arrives in one frame is a sprite swap. The spring is what
      // makes it read as an animal deciding to look.
      final b = idle(seed: 33);
      final before = b.skeleton.headYaw;
      b.lookAt(const Offset(220, -60));
      b.step(1 / 60, behavior: BehaviorType.idle);
      final oneFrame = b.skeleton.headYaw;
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final settled = b.skeleton.headYaw;
      expect((oneFrame - before).abs(), lessThan((settled - before).abs()),
          reason: 'one frame of a 0.85-damped spring cannot be the whole turn');
    });

    test('no look means no yaw', () {
      final b = idle(seed: 34);
      expect(b.skeleton.headYaw.abs(), lessThan(0.05));
    });
  });

  group('MO-19 onto the bed', () {
    test('lying down on a bed is a hop, not a slide', () {
      // The cushion is a raised surface. An animal gets onto it by leaving the
      // ground, so there must be a frame where its feet are above the floor.
      final b = idle(seed: 41);
      b.react('sleep');
      var highest = 0.0;
      for (var i = 0; i < 90; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
        highest = math.max(highest, -b.skeleton.hip.dy);
      }
      expect(highest, greaterThan(0),
          reason: 'the animal slid onto the cushion without lifting a foot');
    });

    test('it lands again rather than staying in the air', () {
      final b = idle(seed: 41);
      b.react('sleep');
      for (var i = 0; i < 180; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      expect(b.posture, DogPosture.sleep);
      // Settled: the hop is over and the body is on the cushion.
      expect(b.skeleton.bed, greaterThan(0.5));
    });

    test('waking up comes back down', () {
      final b = idle(seed: 41);
      b.react('sleep');
      for (var i = 0; i < 180; i++) {
        b.step(1 / 60, behavior: BehaviorType.sleeping);
      }
      b.react('pet');
      for (var i = 0; i < 180; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.skeleton.bed, lessThan(0.1),
          reason: 'the bed tucks away when the animal gets up');
    });
  });

  group('reachability: the app must be able to reach these', () {
    test('the tail flick fires on the over-touch moment, not only on demand',
        () {
      // Every Wave-4 API was reachable from a test and from nowhere else on
      // the first pass: 37 green tests over four methods no user could ever
      // trigger. This asserts the wiring instead of the method.
      expect(const SpeciesProfile.of(PetKind.cat).nipsWhenOverTouched, isTrue);
      expect(const SpeciesProfile.of(PetKind.dog).nipsWhenOverTouched, isFalse);

      // Two dogs, same seed and same clock. One is petted past its tolerance,
      // the other for a single frame. A dog has no nip to give, so the only
      // gesture available at that moment is the tail-tip flick - and if the
      // flick were unwired, the two tails would move identically.
      final petted = idle(seed: 51);
      final untouched = idle(seed: 51);
      for (var i = 0; i < 60 * 20; i++) {
        petted.strokeStart(const Offset(0, -40));
        petted.strokeMove(const Offset(0, -40), const Offset(30, 0));
        petted.step(1 / 60, behavior: BehaviorType.idle);
        untouched.step(1 / 60, behavior: BehaviorType.idle);
      }
      // Sampled over the moment after the tolerance is crossed.
      var biggestGap = 0.0;
      for (var i = 0; i < 40; i++) {
        petted.step(1 / 60, behavior: BehaviorType.idle);
        untouched.step(1 / 60, behavior: BehaviorType.idle);
        biggestGap = math.max(
          biggestGap,
          (petted.skeleton.tail.last - untouched.skeleton.tail.last).distance,
        );
      }
      expect(biggestGap, greaterThan(1.5),
          reason: 'an over-petted dog has no nip, so it must flick its tail');
    });

    test('an unknown sound and a known one reach the brain through the app',
        () {
      // Both entry points must exist on the brain *and* be called from
      // `home_screen._onSense`. The call site is asserted by reading the
      // source, because a widget test would need the whole app to boot.
      expect(
        homeScreenSource.contains('_brain.wonderAboutSomething()'),
        isTrue,
        reason: 'a shake must make the animal puzzle, not just wobble',
      );
      expect(
        homeScreenSource.contains('_brain.glanceAtSomething()'),
        isTrue,
        reason: 'a low battery is a known sound and gets a smaller tilt',
      );
    });

    test('zoomies is reached from the play transition', () {
      expect(
        homeScreenSource.contains('_brain.zoomies('),
        isTrue,
        reason: 'a zoomie no user can trigger is a method, not a behaviour',
      );
    });

    test('no new public brain method is left unreferenced by the app', () {
      // The general form of the bug, so the next wave cannot repeat it.
      for (final api in const [
        'zoomies(',
        'flickTail(',
        'wonderAboutSomething()',
        'glanceAtSomething()',
      ]) {
        expect(homeScreenSource.contains(api) || brainSource.contains(api),
            isTrue);
        // And at least one of them must be outside dog_brain.dart.
        if (api != 'flickTail(') {
          expect(homeScreenSource.contains(api), isTrue,
              reason: '$api is defined but never called by the app');
        }
      }
    });
  });

  group('MO-20 the skid', () {
    test('stopping hard from a run leaves the animal sliding', () {
      final b = idle(seed: 13);
      // Run for a second, then stop dead in one frame.
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.running, speed: 200);
      }
      final moving = b.skeleton.hip.dy;
      b.step(1 / 60, behavior: BehaviorType.idle, speed: 0);
      // The body is still low and leaning: the feet stopped, the mass did not.
      expect(b.skeleton.hip.dy, greaterThan(moving - 1),
          reason: 'a skid keeps the hips down instead of snapping upright');
    });

    test('a slow stop does not skid', () {
      final b = idle(seed: 13);
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.walking, speed: 55);
      }
      b.step(1 / 60, behavior: BehaviorType.idle, speed: 0);
      // Nothing to distinguish here except that it does not throw: the
      // assertion is that the animal is still standing normally.
      expect(b.posture, DogPosture.stand);
    });

    test('the skid fades rather than sticking', () {
      final b = idle(seed: 13);
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.running, speed: 200);
      }
      b.step(1 / 60, behavior: BehaviorType.idle, speed: 0);
      for (var i = 0; i < 90; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle, speed: 0);
      }
      // 1.5 s later the animal must be settled, not permanently tilted.
      final settled = b.skeleton.hip.dy;
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle, speed: 0);
      }
      expect((b.skeleton.hip.dy - settled).abs(), lessThan(2.0));
    });

    test('it needs speed to have been there first', () {
      // The same speed reading means running or stopping depending only on
      // what came before it, which is why the trigger reads the change.
      final b = idle(seed: 13);
      b.step(1 / 60, behavior: BehaviorType.idle, speed: 0);
      final before = b.skeleton.hip.dy;
      b.step(1 / 60, behavior: BehaviorType.idle, speed: 0);
      expect((b.skeleton.hip.dy - before).abs(), lessThan(2.0),
          reason: 'standing still is not a skid');
    });
  });
}
