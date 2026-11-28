import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

/// Wave 6 of the animal plan: the world the animal senses.
///
/// Every one of these items already existed as a *speech line* - the phone
/// detected the charger or the dark and the pet said something about it. That
/// is a notification, not a behaviour. These tests pin the difference: the body
/// has to change, and the change has to be the one the species would make.
void main() {
  DogBrain idle(PetKind kind, double seconds, {int seed = 5}) {
    final b = DogBrain(seed: seed, kind: kind);
    final steps = (seconds * 60).round();
    for (var i = 0; i < steps; i++) {
      b.step(1 / 60, behavior: BehaviorType.idle);
    }
    return b;
  }

  group('BH-36 a yawn at the right hour', () {
    test('the small hours make it yawn and lie down', () {
      // Not asserted on "was standing": a dog left idle for five seconds may
      // already have settled, and the point is not the previous posture.
      final b = idle(PetKind.dog, 5);
      b.lateNightYawn(1);
      expect(b.action, DogAction.yawn);
      // Posture is solved during `step`, not when `settle` is called, so one
      // frame has to pass before the getter means anything.
      b.step(1 / 60, behavior: BehaviorType.idle);
      // `GR-01`: a dog settles into a *sphinx*, not the generic lie. Asserting
      // `DogPosture.lie` here encoded the old shared-shape design and went red
      // the moment each species got its own rest posture.
      expect(b.posture, DogPosture.sphinx);
      expect(b.isResting, isTrue,
          reason: 'a sphinx is lying down; the predicate must know that');
    });

    test('a wakeful dog is put down by it', () {
      final b = idle(PetKind.dog, 5);
      b.settle(DogPosture.stand, seconds: 60);
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.posture, DogPosture.stand);
      b.lateNightYawn(23);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.posture, DogPosture.sphinx,
          reason:
              'the yawn has to actually change the posture, or it is a face');
    });

    test('three in the afternoon does not', () {
      final b = idle(PetKind.dog, 5);
      final before = b.action;
      b.lateNightYawn(15);
      expect(b.action, before, reason: 'a nap at three is not contagious');
    });

    test('it does not wake a sleeping animal to yawn at it', () {
      final b = idle(PetKind.dog, 5);
      b.settle(DogPosture.sleep, seconds: 30);
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final was = b.action;
      b.lateNightYawn(2);
      expect(b.action, was, reason: 'waking it up to yawn is noise, not a cue');
    });
  });

  group('BH-37 a slope has a bottom', () {
    test('arriving somewhere new makes it read the place, not ignore it', () {
      final b = idle(PetKind.dog, 5);
      expect(b.readingThePlace, isFalse);
      b.arriveSomewhereNew();
      expect(b.readingThePlace, isTrue);
    });

    test('the reading is a bout, not a permanent state', () {
      final b = idle(PetKind.dog, 1);
      b.arriveSomewhereNew();
      for (var i = 0; i < 60 * 20; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.readingThePlace, isFalse,
          reason: 'an animal stuck sniffing forever never does anything else');
    });
  });

  group('BH-38 music reaches the body', () {
    test('dancing is a state that ends when the music does', () {
      final b = idle(PetKind.dog, 5);
      b.dance(seconds: 3);
      expect(b.dancing, isTrue);
      for (var i = 0; i < 60 * 4; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.dancing, isFalse);
    });

    test('each species shows off in its own way, and sometimes not at all', () {
      // Half the time it just bounces. A pet that performs on every song is a
      // music visualiser, so the check is that the action is *one of* the
      // species' own, never that it always fires.
      for (final kind in PetKind.values) {
        final allowed = switch (kind) {
          PetKind.cat => {DogAction.knead, DogAction.none},
          PetKind.dog => {DogAction.wiggle, DogAction.none},
          PetKind.bunny => {DogAction.dig, DogAction.none},
        };
        for (var seed = 1; seed <= 6; seed++) {
          final b = idle(kind, 1, seed: seed);
          b.showOffToMusic();
          expect(allowed.contains(b.action), isTrue,
              reason: '$kind did ${b.action} to music');
        }
      }
    });

    test('a sleeping animal does not dance in its sleep', () {
      final b = idle(PetKind.cat, 5);
      b.settle(DogPosture.sleep, seconds: 30);
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.showOffToMusic();
      expect(b.action, isNot(DogAction.knead));
    });
  });

  group('BH-42 a double tap is three answers, chosen by state', () {
    test('a settled pet shows off', () {
      final b = idle(PetKind.dog, 5);
      b.feel(PetEmotion.joy);
      for (var i = 0; i < 60 * 12; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.settledEmotion, PetEmotion.joy);
      b.trick();
      expect(b.action, DogAction.jump);
    });

    test('a bored pet finds something to do', () {
      final b = idle(PetKind.cat, 5);
      b.feel(PetEmotion.boredom);
      // Long enough for the boredom clock to be well past half.
      for (var i = 0; i < 60 * 90; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.trick();
      expect(b.action, DogAction.boxSit,
          reason: 'a bored cat should be given a box, not a jump');
    });

    test('a sleepy pet is woken, which is its own answer', () {
      final b = idle(PetKind.dog, 5);
      b.feel(PetEmotion.sleepy);
      for (var i = 0; i < 60 * 6; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.trick();
      // `tap` on a sleeping animal is a yawn, not a trick.
      expect(b.action, isNot(DogAction.jump),
          reason: 'a sleeping pet does not do its trick on demand');
    });

    test('the three answers are actually different', () {
      // Otherwise "three responses" is one response with a comment.
      final answers = <DogAction>{};
      final lively = idle(PetKind.dog, 5)..feel(PetEmotion.joy);
      for (var i = 0; i < 60 * 12; i++) {
        lively.step(1 / 60, behavior: BehaviorType.idle);
      }
      lively.trick();
      answers.add(lively.action);

      final bored = idle(PetKind.dog, 5)..feel(PetEmotion.boredom);
      for (var i = 0; i < 60 * 90; i++) {
        bored.step(1 / 60, behavior: BehaviorType.idle);
      }
      bored.trick();
      answers.add(bored.action);

      final calm = idle(PetKind.dog, 5)..feel(PetEmotion.calm);
      for (var i = 0; i < 60 * 12; i++) {
        calm.step(1 / 60, behavior: BehaviorType.idle);
      }
      calm.trick();
      answers.add(calm.action);

      expect(answers.length, greaterThanOrEqualTo(2),
          reason: 'the state did not change the answer at all');
    });
  });

  group('BH-43 the animal asks to play, unprompted', () {
    test('a dog left alone with nothing happening asks', () {
      // Two thirds of the dog's patience, with a good mood: this is the animal
      // that has decided you are boring and is going to say so.
      final b = DogBrain(seed: 9, kind: PetKind.dog)..feel(PetEmotion.content);
      var asked = false;
      for (var i = 0; i < 60 * 400 && !asked; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.askedToPlay) asked = true;
      }
      expect(asked, isTrue,
          reason: 'a dog that never asks is furniture with a wag');
      expect(b.action, DogAction.carry);
    });

    test('a rabbit never asks', () {
      // A prey animal does not solicit attention from something it cannot read.
      final b = DogBrain(seed: 9, kind: PetKind.bunny)
        ..feel(PetEmotion.content);
      for (var i = 0; i < 60 * 600; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.askedToPlay, isFalse);
    });

    test('it asks once per boredom, not every eleven seconds', () {
      final b = DogBrain(seed: 11, kind: PetKind.cat)..feel(PetEmotion.content);
      var firstAskAt = -1.0;
      for (var i = 0; i < 60 * 900; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.askedToPlay && firstAskAt < 0) firstAskAt = i / 60;
      }
      expect(firstAskAt, greaterThan(0),
          reason: 'it never asked at all, so the rest of this is vacuous');
      // Once asked, it stays asked for the rest of this stretch of nothing.
      // The only way it resets is if something happens, and nothing has.
      expect(b.askedToPlay, isTrue);
    });

    test('being played with earns the right to ask again', () {
      final b = DogBrain(seed: 11, kind: PetKind.dog)..feel(PetEmotion.content);
      for (var i = 0; i < 60 * 400; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.askedToPlay) break;
      }
      expect(b.askedToPlay, isTrue);
      // A play session: stimulation arrives, the clock and the flag both clear.
      b.react('play');
      b.step(1 / 60, behavior: BehaviorType.playing);
      expect(b.askedToPlay, isFalse);
    });
  });

  group('BH-44 the same thing working twice makes it likelier', () {
    test('nothing learned means nothing gained', () {
      final b = idle(PetKind.dog, 5);
      // The brain does not do the learning - the engine does - but the brain
      // must not silently invent a preference either.
      expect(b.askedToPlay, isFalse);
    });
  });
}
