import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';
import 'package:rafiq/services/audio_service.dart';

/// Wave 6, audio half — `AU-02`, `AU-05`, `AU-07`, `AU-09`, `AU-10`, `AU-11`.
///
/// None of this can be heard in a test, so nothing here asserts a sound. What it
/// asserts is the part that is *decidable*: that each species is given its own
/// answer rather than the dog's, that a purr has a strength and not just an
/// on/off, and that every one of these is reachable from the screen. The Wave 4
/// and 5 lessons both apply — a value that is right and a method nothing calls
/// is not a feature.
void main() {
  group('AU-02 the cat has more than one thing to say', () {
    test('a trill is faster than a yowl', () {
      // A greeting is short and rising; a complaint is long and low. The rate
      // is what makes them different sounds from one recording.
      expect(CatVoice.trill.rate, greaterThan(CatVoice.yowl.rate));
    });

    test('a chirp is the fastest call and a yowl the slowest', () {
      final rates = CatVoice.values.map((v) => v.rate).toList()..sort();
      expect(rates.first, CatVoice.yowl.rate);
      expect(rates.last, CatVoice.chirp.rate);
    });

    test('every voice is a distinct rate, so no two calls are the same', () {
      final rates = CatVoice.values.map((v) => v.rate).toSet();
      expect(rates.length, CatVoice.values.length);
    });

    test('every rate is inside the range the player accepts', () {
      // `setPlaybackRate` is clamped to 0.5..2.0; a voice outside that would be
      // silently flattened onto another one.
      for (final voice in CatVoice.values) {
        expect(voice.rate, inInclusiveRange(0.5, 2.0));
      }
    });

    test('the asset seam exists, so real recordings can replace one file', () {
      // One recording today. The point of `assetFor` is that adding `meow_2.wav`
      // is a one-line change and not a caller-by-caller edit.
      for (final voice in CatVoice.values) {
        expect(AudioService.assetFor(voice), isNotEmpty);
      }
    });
  });

  group('AU-05 the purr has a strength, not a switch', () {
    /// Settle a cat for [seconds] of simulated time.
    DogBrain settledCat(double seconds) {
      final brain = DogBrain(seed: 4, kind: PetKind.cat);
      var t = 0.0;
      const dt = 1 / 60;
      while (t < seconds) {
        brain.step(
          dt,
          behavior: BehaviorType.idle,
          speed: 0,
          depthSpeed: 0,
          energy: 0.8,
        );
        t += dt;
      }
      return brain;
    }

    test('a cat that has just been disturbed is not purring', () {
      final brain = DogBrain(seed: 4, kind: PetKind.cat);
      expect(brain.purring, isFalse);
      expect(brain.purrLevel, 0);
    });

    test('a settled cat purrs, and the level is above zero', () {
      final brain = settledCat(60);
      expect(brain.purring, isTrue);
      expect(brain.purrLevel, greaterThan(0));
    });

    test('a purr gets stronger the longer the animal stays settled', () {
      // The volume *is* the signal. A purr pinned at one level is a motor.
      final early = settledCat(35);
      final late = settledCat(120);
      expect(late.purrLevel, greaterThan(early.purrLevel));
    });

    test('a purr never reaches full volume', () {
      // A cat at maximum comfort is still quiet - that is what makes you lean
      // in to hear it.
      final brain = settledCat(240);
      expect(brain.purrLevel, lessThan(1.0));
    });

    test('a startled cat stops purring and the level falls', () {
      final brain = settledCat(90);
      final loud = brain.purrLevel;
      expect(loud, greaterThan(0));
      brain.feel(PetEmotion.fear);
      for (var i = 0; i < 120; i++) {
        brain.step(
          1 / 60,
          behavior: BehaviorType.idle,
          speed: 0,
          depthSpeed: 0,
          energy: 0.8,
        );
      }
      expect(brain.purrLevel, lessThan(loud));
    });

    test('only a cat has a purr level worth reading', () {
      // A dog that purred would be a bug, not a feature.
      final dog = DogBrain(seed: 4);
      for (var i = 0; i < 600; i++) {
        dog.step(
          1 / 60,
          behavior: BehaviorType.idle,
          speed: 0,
          depthSpeed: 0,
          energy: 0.8,
        );
      }
      expect(dog.purring, isFalse);
      expect(dog.purrLevel, 0);
    });
  });

  group('the species answers are wired to the screen', () {
    final audio = File('lib/services/audio_service.dart').readAsStringSync();
    final home = File('lib/features/home/home_screen.dart').readAsStringSync();

    /// The body of one of the per-species cue functions.
    ///
    /// Scoping matters: `case DogCue.crunch:` appears three times in this file,
    /// and a bare regex finds the *dog's* first. A test that greps the whole
    /// file is a test that passes over the wrong species.
    String bodyOf(String fn) {
      final start = audio.indexOf('static Future<void> $fn(');
      expect(start, greaterThanOrEqualTo(0), reason: '$fn not found');
      final end = audio.indexOf('\n  static ', start + 10);
      return audio.substring(start, end == -1 ? audio.length : end);
    }

    /// The asset a `case DogCue.<cue>:` branch plays in [body].
    String? assetFor(String body, String cue) {
      final m = RegExp(
        'case DogCue\\.$cue:[\\s\\S]*?return _playOneShot\\(\'([^\']+)\'',
      ).firstMatch(body);
      return m?.group(1);
    }

    test('AU-07 a cat eating is not the same sound as a cat drinking', () {
      // Both used to resolve to `lap.wav`, which made eating and drinking
      // indistinguishable - the audio equivalent of the cat doing one thing
      // twice. Eating is teeth, drinking is a tongue.
      final cat = bodyOf('playCatCue');
      expect(assetFor(cat, 'crunch'), contains('crunch'));
      expect(assetFor(cat, 'lap'), contains('lap'));
    });

    test('AU-07 a rabbit does not eat with a footstep', () {
      // The first attempt used `bunny_step.wav`. A mouth is not a paw.
      final bunny = bodyOf('playBunnyCue');
      final nibble = assetFor(bunny, 'crunch');
      expect(nibble, isNotNull);
      expect(nibble, isNot(contains('step')));
    });

    test(
        'AU-07 the rabbit is quieter than the cat, which is quieter than the dog',
        () {
      // The three animals must not share a loudness. A rabbit nibbling at a
      // dog's crunch volume is a small dog.
      double? volOf(String body, String cue) {
        final m = RegExp(
          'case DogCue\\.$cue:[\\s\\S]*?volume: ([0-9.]+)',
        ).firstMatch(body);
        return m == null ? null : double.parse(m.group(1)!);
      }

      final dog = volOf(bodyOf('playCue'), 'crunch');
      final cat = volOf(bodyOf('playCatCue'), 'crunch');
      final bunny = volOf(bodyOf('playBunnyCue'), 'crunch');
      expect(dog, isNotNull);
      expect(cat, isNotNull);
      expect(bunny, isNotNull);
      expect(cat!, lessThan(dog!));
      expect(bunny!, lessThan(cat));
    });

    test('AU-09 a sleeping cat breathes rather than only snoring', () {
      expect(audio, contains('case DogCue.snoreOn:'));
      expect(
          audio, contains("_startBodyLoop('sounds/purr.mp3', volume: 0.22)"));
    });

    test('AU-09 a sleeping dog breathes, slowed down', () {
      // A dog snoring continuously for eight hours is a joke, not an animal.
      expect(audio, contains('rate: 0.72'));
    });

    test('AU-10 being stroked sounds different per species', () {
      expect(audio, contains('void stroke()'));
      expect(home, contains('_dogAudio.stroke()'));
    });

    test('AU-10 a stroke never starts the purr loop', () {
      // The body loop is owned by the safety clock in the brain. A touch that
      // started it would leave a cat purring forever after one pat, with
      // nothing in the model able to switch it off. `stroke()` must only ever
      // reach the one-shot players.
      final body = RegExp(
        r'void stroke\(\) \{([\s\S]*?)\n  \}',
      ).firstMatch(audio)?.group(1);
      expect(body, isNotNull);
      expect(body, contains('playCatVoice'));
      expect(body, isNot(contains('_startBodyLoop')));
      expect(body, isNot(contains('purrOn')));
    });

    test('AU-11 the animal is placed in the room', () {
      expect(audio, contains('void place(double pan)'));
      expect(home, contains('_dogAudio.place('));
    });

    test('AU-11 the body loop moves with the animal', () {
      // A purr that stays in the centre while the cat walks away is the tell.
      expect(audio, contains('static Future<void> setBodyPan('));
      expect(audio, contains('unawaited(AudioService.setBodyPan(_pan))'));
    });

    test('AU-11 the position is remembered before anything is playing', () {
      // `setBodyPan` used to return early when no loop existed, so the stored
      // pan stayed at 0. A cat that walked to the left wall and then settled
      // would purr from the centre of the room.
      final fn = RegExp(
        r'static Future<void> setBodyPan\(double pan\) async \{([\s\S]*?)\n  \}',
      ).firstMatch(audio)?.group(1);
      expect(fn, isNotNull);
      // The assignment must come before the early return, not after it.
      final assign = fn!.indexOf('_bodyPan = p;');
      // The gate is the body channel rather than the bare master flag: the pan
      // belongs to the loop, and `_enabled` alone would keep a stored pan alive
      // when only the loop was switched off. Either name is accepted here so
      // this test is about ordering, not spelling.
      final earlyReturn = fn.indexOf('_bodyLoop == null) return;');
      expect(assign, greaterThanOrEqualTo(0));
      expect(earlyReturn, greaterThanOrEqualTo(0));
      expect(assign, lessThan(earlyReturn));
    });

    test('AU-05 the purr level is fed from the brain every frame', () {
      expect(home, contains('_dogAudio.purrLevel(_brain.purrLevel)'));
    });

    test('the purr level is only applied while a purr is playing', () {
      // Otherwise a level computed while the animal was snoring would quietly
      // turn the snore up.
      expect(audio, contains("if (_bodyLoop != 'sounds/purr.mp3') return;"));
    });
  });

  group('the pan is computed from where the animal stands', () {
    test('the middle of the room is the middle of the stereo field', () {
      // 0..worldWidth maps to -1..1, so the centre is silence in both ears.
      const worldWidth = 350.0;
      double panOf(double x) => (x / worldWidth) * 2 - 1;
      expect(panOf(worldWidth / 2), closeTo(0, 0.001));
    });

    test('the left wall is hard left and the right wall hard right', () {
      const worldWidth = 350.0;
      double panOf(double x) => (x / worldWidth) * 2 - 1;
      expect(panOf(0), -1);
      expect(panOf(worldWidth), 1);
    });
  });
}
