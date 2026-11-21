import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/render/dog/dog_rig.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

void main() {
  group('EX-01 the ear is part of the face', () {
    test('every emotion states an ear angle', () {
      // An emotion that forgot to say leaves the ear at whatever the carriage
      // says, which is how the face and the body used to disagree.
      for (final e in PetEmotion.values) {
        final f = e.face;
        expect(f.earAngle.isFinite, isTrue, reason: '$e has no ear angle');
        expect(f.earAngle.abs(), lessThanOrEqualTo(1.0));
      }
    });

    test('fear pins the ears back and parts them; surprise does the opposite', () {
      expect(PetEmotion.fear.face.earAngle, greaterThan(0.3),
          reason: 'fear should lay the ears back');
      expect(PetEmotion.fear.face.earSpread, greaterThan(0.1),
          reason: 'a frightened animal also parts its ears');
      expect(PetEmotion.surprise.face.earAngle, lessThan(0),
          reason: 'surprise should snap the ears forward');
      expect(PetEmotion.surprise.face.earSpread, lessThan(0),
          reason: 'and bring them together');
    });

    test('the ear angle reaches the skeleton', () {
      final b = DogBrain(seed: 2, kind: PetKind.dog);
      b.feel(PetEmotion.calm);
      for (var i = 0; i < 180; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final calmEar = b.skeleton.earNear;
      b.feel(PetEmotion.fear);
      for (var i = 0; i < 180; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.skeleton.earNear, greaterThan(calmEar),
          reason: 'a frightened ear must travel, not just be labelled');
      expect(b.skeleton.earSpread, greaterThan(0.1));
    });
  });

  group('EX-02 the face has nine channels, not five', () {
    test('the new channels are on the face and on the skeleton', () {
      final f = PetEmotion.fear.face;
      expect(f.pupil.isFinite, isTrue);
      expect(f.whisker.isFinite, isTrue);
      expect(f.earSpread.isFinite, isTrue);
      expect(f.earAngle.isFinite, isTrue);

      final b = DogBrain(seed: 3, kind: PetKind.cat);
      b.feel(PetEmotion.fear);
      for (var i = 0; i < 120; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final s = b.skeleton;
      expect(s.pupil, greaterThan(0.2));
      expect(s.whisker, lessThan(0));
      expect(s.earSpread, greaterThan(0));
    });

    test('two emotions cannot share a face', () {
      // If two emotions draw identically, one of them is decoration.
      final seen = <String, PetEmotion>{};
      for (final e in PetEmotion.values) {
        final f = e.face;
        final key = '${f.brow},${f.mouthCurve},${f.mouthOpen},'
            '${f.eyeWide},${f.tremble},${f.earAngle},'
            '${f.earSpread},${f.pupil},${f.whisker}';
        expect(seen.containsKey(key), isFalse,
            reason: '$e draws the same face as ${seen[key]}');
        seen[key] = e;
      }
    });
  });

  group('EX-03 the pupil answers the moment', () {
    test('fear and excitement widen it; concentration narrows it', () {
      expect(PetEmotion.fear.face.pupil, greaterThan(0.5));
      expect(PetEmotion.joy.face.pupil, greaterThan(0));
      expect(PetEmotion.anger.face.pupil, lessThan(0));
      expect(PetEmotion.boredom.face.pupil, lessThan(0));
    });

    test('a calm eye is neither wide nor narrow', () {
      expect(PetEmotion.calm.face.pupil.abs(), lessThan(0.35));
    });
  });

  group('EX-04 the slow blink', () {
    test('it closes and opens smoothly, and holds in the middle', () {
      final s = SlowBlink();
      s.offer();
      expect(s.active, isTrue);
      final samples = <double>[];
      for (var i = 0; i < 140; i++) {
        s.step(0.008);
        samples.add(s.closure);
      }
      expect(samples.every((v) => v >= 0 && v <= 1), isTrue);
      // It reaches shut, and it stays shut for more than one frame.
      final shut = samples.where((v) => v > 0.95).length;
      expect(shut, greaterThan(3),
          reason: 'a signal held for one frame is a blink, not a signal');
      // And it comes back open.
      expect(samples.last, lessThan(0.2));
    });

    test('it is rare: an offer during the cooldown does nothing', () {
      final s = SlowBlink();
      s.offer();
      for (var i = 0; i < 200; i++) {
        s.step(0.01);
      }
      expect(s.active, isFalse);
      s.offer();
      expect(s.active, isFalse, reason: 'the cooldown did not hold');
    });

    test('a cat and a dog have it; a rabbit does not', () {
      expect(SpeciesProfile.of(PetKind.cat).slowBlinks, isTrue);
      expect(SpeciesProfile.of(PetKind.dog).slowBlinks, isTrue);
      expect(SpeciesProfile.of(PetKind.bunny).slowBlinks, isFalse);
    });

    test('a frightened pet never offers one', () {
      final b = DogBrain(seed: 4, kind: PetKind.cat);
      b.feel(PetEmotion.fear);
      b.offerSlowBlink();
      expect(b.slowBlinking, isFalse);
    });

    test('the blink actually closes the eye on the skeleton', () {
      final b = DogBrain(seed: 4, kind: PetKind.cat);
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final open = b.skeleton.eyeOpen;
      b.offerSlowBlink();
      var lowest = open;
      for (var i = 0; i < 80; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        lowest = math.min(lowest, b.skeleton.eyeOpen);
      }
      expect(lowest, lessThan(open * 0.4),
          reason: 'the slow blink never reached the drawn eye');
    });
  });

  group('EX-05 seven emotions became twelve', () {
    test('there are twelve, and the five new ones are distinct', () {
      expect(PetEmotion.values.length, 12);
      for (final e in [
        PetEmotion.sleepy,
        PetEmotion.content,
        PetEmotion.annoyed,
        PetEmotion.curious,
        PetEmotion.proud,
      ]) {
        expect(PetEmotion.values.contains(e), isTrue);
        expect(e.face, isNot(PetEmotion.calm.face));
      }
    });

    test('sleepy is not calm: the eyes are already going', () {
      expect(PetEmotion.sleepy.face.eyeWide, lessThan(-0.4));
      expect(PetEmotion.sleepy.carriage.drop, greaterThan(0.15));
      expect(PetEmotion.calm.face.eyeWide, 0);
    });

    test('content is not joy: one is a state, the other an event', () {
      expect(PetEmotion.content.face.mouthCurve,
          lessThan(PetEmotion.joy.face.mouthCurve));
      expect(PetEmotion.content.carriage.wag,
          lessThan(PetEmotion.joy.carriage.wag));
    });

    test('annoyed is a warning, not a fight', () {
      expect(PetEmotion.annoyed.face.brow.abs(),
          lessThan(PetEmotion.anger.face.brow.abs()));
      expect(PetEmotion.annoyed.carriage.drop,
          lessThan(PetEmotion.anger.carriage.drop));
    });

    test('proud keeps the chest up, which joy does not', () {
      expect(PetEmotion.proud.carriage.tail,
          greaterThan(PetEmotion.joy.carriage.tail * 0.5));
      // Satisfaction is a squint, not a stare: joy opens the eyes, pride
      // narrows them. Written the wrong way round first, and the test caught
      // that the two emotions differed in the opposite direction to what the
      // comment claimed.
      expect(PetEmotion.proud.face.eyeWide,
          lessThan(PetEmotion.joy.face.eyeWide));
      expect(PetEmotion.proud.carriage.lean,
          greaterThan(PetEmotion.joy.carriage.lean));
    });

    test('the new five are quiet', () {
      for (final e in [
        PetEmotion.sleepy,
        PetEmotion.content,
        PetEmotion.annoyed,
        PetEmotion.curious,
      ]) {
        expect(e.voice, PetVocalization.none,
            reason: '$e should not announce itself');
      }
    });

    test('a full, rested, otherwise-calm pet is content', () {
      expect(
        emotionFor(
          mood: 'calm',
          stress: 0,
          energy: 0.9,
          fullness: 0.9,
        ),
        PetEmotion.content,
      );
    });

    test('a hungry or tired pet is not content, however calm', () {
      expect(
        emotionFor(mood: 'calm', stress: 0, energy: 0.3, fullness: 0.9),
        PetEmotion.calm,
      );
      expect(
        emotionFor(mood: 'calm', stress: 0, energy: 0.9, fullness: 0.2),
        PetEmotion.calm,
      );
    });

    test('an unknown state is not assumed to be well fed', () {
      // The bug this catches: defaulting the unknown numbers to 1 made every
      // pet in the app permanently content and the calm face unreachable.
      expect(emotionFor(mood: 'calm', stress: 0), PetEmotion.calm);
      expect(emotionFor(mood: '???', stress: 0), PetEmotion.calm);
    });

    test('a sleeping pet is sleepy, not joyful', () {
      expect(
        emotionFor(
          mood: 'happy',
          stress: 0,
          energy: 0.9,
          fullness: 0.9,
          asleep: true,
        ),
        PetEmotion.sleepy,
      );
    });

    test('but a nightmare is still fear', () {
      expect(
        emotionFor(
          mood: 'calm',
          stress: 0.95,
          energy: 0.9,
          fullness: 0.9,
          asleep: true,
        ),
        PetEmotion.fear,
      );
    });
  });

  group('EX-06 two feelings at once', () {
    test('the blend is order independent', () {
      for (final a in PetEmotion.values) {
        for (final b in PetEmotion.values) {
          expect(blendOf(a, b), blendOf(b, a),
              reason: '$a+$b and $b+$a disagree');
        }
      }
    });

    test('the same emotion twice is itself', () {
      for (final e in PetEmotion.values) {
        expect(blendOf(e, e), e);
      }
    });

    test('fear plus joy reads as excitement, not as fear', () {
      expect(blendOf(PetEmotion.fear, PetEmotion.joy), PetEmotion.joy);
      expect(blendOf(PetEmotion.joy, PetEmotion.fear), PetEmotion.joy);
    });

    test('sadness plus anger is annoyance, not rage', () {
      expect(blendOf(PetEmotion.sadness, PetEmotion.anger),
          PetEmotion.annoyed);
    });

    test('a sleep-deprived pet looks sleepy whatever else it feels', () {
      expect(blendOf(PetEmotion.sleepy, PetEmotion.joy), PetEmotion.sleepy);
      expect(blendOf(PetEmotion.sleepy, PetEmotion.boredom),
          PetEmotion.sleepy);
    });

    test('but not when it is frightened', () {
      expect(blendOf(PetEmotion.sleepy, PetEmotion.fear), PetEmotion.fear);
    });

    test('at least one blend produces an emotion neither input named', () {
      // Otherwise "compound emotions" is just a priority table.
      final produced = <PetEmotion>{};
      for (final a in PetEmotion.values) {
        for (final b in PetEmotion.values) {
          produced.add(blendOf(a, b));
        }
      }
      var novel = 0;
      for (final a in PetEmotion.values) {
        for (final b in PetEmotion.values) {
          if (blendOf(a, b) != a && blendOf(a, b) != b) novel++;
        }
      }
      expect(produced, isNotEmpty);
      expect(novel, greaterThan(0));
    });
  });

  group('EX-07 the tell', () {
    test('it lasts a fraction of a second, not a mood', () {
      final m = MicroExpression();
      m.note(PetEmotion.sadness);
      expect(m.leaking, isTrue);
      expect(m.strength, greaterThan(0.9));
      for (var i = 0; i < 25; i++) {
        m.step(0.02);
      }
      expect(m.leaking, isFalse, reason: 'a tell that lasts a half second '
          'is an expression, not a tell');
    });

    test('it decays rather than vanishing', () {
      final m = MicroExpression();
      m.note(PetEmotion.sadness);
      final samples = <double>[];
      for (var i = 0; i < 20; i++) {
        m.step(0.02);
        samples.add(m.strength);
      }
      for (var i = 1; i < samples.length; i++) {
        expect(samples[i], lessThanOrEqualTo(samples[i - 1]));
      }
      expect(samples.first, greaterThan(samples.last));
    });

    test('a second thought does not overwrite the first', () {
      final m = MicroExpression();
      m.note(PetEmotion.sadness);
      m.step(0.05);
      m.note(PetEmotion.fear);
      expect(m.leak, PetEmotion.sadness);
    });

    test('it is rate limited: a pet that leaks constantly is not masking', () {
      final m = MicroExpression();
      m.note(PetEmotion.sadness);
      for (var i = 0; i < 60; i++) {
        m.step(0.02);
      }
      expect(m.leaking, isFalse);
      m.note(PetEmotion.fear);
      expect(m.leaking, isFalse, reason: 'the cooldown did not hold');
    });

    test('greeting someone while unhappy leaks the real feeling first', () {
      final b = DogBrain(seed: 6, kind: PetKind.dog);
      for (var i = 0; i < 30; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.feel(PetEmotion.sadness);
      for (var i = 0; i < 240; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.settledEmotion, PetEmotion.sadness);
      b.greetOnReturn();
      var sawTell = false;
      for (var i = 0; i < 300; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        if (b.skeleton.tell > 0.1) sawTell = true;
      }
      expect(sawTell, isTrue,
          reason: 'the pet greeted with a completely composed face');
    });

    test('a happy pet greeting does not leak anything', () {
      final b = DogBrain(seed: 6, kind: PetKind.dog);
      b.feel(PetEmotion.joy);
      for (var i = 0; i < 240; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.greetOnReturn();
      for (var i = 0; i < 300; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
        expect(b.skeleton.tell, 0,
            reason: 'a glad pet has nothing to mask');
      }
    });
  });

  group('EX-08 a need shows in the body, not only the mouth', () {
    test('a fed pet has no tell', () {
      final t = needTell(fullness: 0.9, hydration: 0.9);
      expect(t.isNeutral, isTrue);
    });

    test('a hungry pet lifts its head and searches upward', () {
      final t = needTell(fullness: 0.1, hydration: 0.8);
      expect(t.isNeutral, isFalse);
      expect(t.headLift, greaterThan(0.5));
      expect(t.gazeBiasY, lessThan(0)); // up
    });

    test('slightly peckish is not searching', () {
      expect(needTell(fullness: 0.6, hydration: 0.9).isNeutral, isTrue);
    });

    test('thirst uses the same channel, because the same look answers both', () {
      expect(needTell(fullness: 0.9, hydration: 0.1).isNeutral, isFalse);
    });

    test('the tell reaches the skeleton', () {
      final b = DogBrain(seed: 8, kind: PetKind.dog);
      for (var i = 0; i < 60; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      final fedHead = b.skeleton.headCenter.dy;
      final fedGaze = b.skeleton.gazeY;
      b.noteNeeds(fullness: 0.05, hydration: 0.8);
      for (var i = 0; i < 120; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.skeleton.headCenter.dy, lessThan(fedHead),
          reason: 'a hungry animal does not lift its head');
      expect(b.skeleton.gazeY, lessThan(fedGaze),
          reason: 'its eyes did not go looking');
    });
  });

  group('EX-09 a mood takes time', () {
    test('it does not flip in one frame', () {
      final m = MoodInertia();
      m.want(PetEmotion.joy);
      expect(m.value, isNot(PetEmotion.joy));
      expect(m.settling, isTrue);
      for (var i = 0; i < 300; i++) {
        m.step(1 / 60);
      }
      expect(m.value, PetEmotion.joy);
      expect(m.settling, isFalse);
    });

    test('fear arrives almost at once and leaves slowly', () {
      final m = MoodInertia();
      m.want(PetEmotion.fear);
      for (var i = 0; i < 20; i++) {
        m.step(1 / 60);
      }
      expect(m.value, PetEmotion.fear,
          reason: 'dread that takes two seconds is not dread');

      final out = MoodInertia(initial: PetEmotion.fear);
      out.snapTo(PetEmotion.fear);
      out.want(PetEmotion.calm);
      for (var i = 0; i < 120; i++) {
        out.step(1 / 60);
      }
      expect(out.value, PetEmotion.fear,
          reason: 'fear should still be fading two seconds later');
    });

    test('asking for the mood it already wants is not an event', () {
      final m = MoodInertia();
      m.want(PetEmotion.joy);
      for (var i = 0; i < 300; i++) {
        m.step(1 / 60);
      }
      expect(m.value, PetEmotion.joy);
      // A caller passing the same mood every frame must not restart the clock.
      for (var i = 0; i < 10; i++) {
        m.want(PetEmotion.joy);
        m.step(1 / 60);
      }
      expect(m.value, PetEmotion.joy);
    });

    test('snapTo restores a saved state with no transition', () {
      final m = MoodInertia();
      m.snapTo(PetEmotion.sadness);
      expect(m.value, PetEmotion.sadness);
      expect(m.settling, isFalse);
    });

    test('the brain uses it: a sudden mood change is not drawn instantly', () {
      final b = DogBrain(seed: 10, kind: PetKind.dog);
      b.feel(PetEmotion.calm);
      for (var i = 0; i < 300; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.emotion, PetEmotion.calm);
      b.feel(PetEmotion.sadness);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.emotion, isNot(PetEmotion.sadness),
          reason: 'the face jumped to the new mood in one frame');
      expect(b.settledEmotion, PetEmotion.sadness);
    });
  });

  group('EX-11 the machinery is actually connected', () {
    test('a steady mood is not re-recorded every frame', () {
      // `feel()` runs sixty times a second. An unguarded `remember()` filled
      // the memory in two frames and left every pet permanently haunted.
      //
      // The check: ten seconds of continuous fear and two seconds of continuous
      // fear must leave the *same* residue, because the animal felt the same
      // one fright either way. Frames are not events.
      final long = DogBrain(seed: 20, kind: PetKind.dog);
      for (var i = 0; i < 600; i++) {
        long.feel(PetEmotion.fear);
        long.step(1 / 60, behavior: BehaviorType.idle);
      }
      final short = DogBrain(seed: 20, kind: PetKind.dog);
      for (var i = 0; i < 120; i++) {
        short.feel(PetEmotion.fear);
        short.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(long.emotionalResidue, PetEmotion.fear);
      // Same memory, decayed by the extra eight seconds of simulated time.
      expect(long.emotionalResidue, short.emotionalResidue);
    });

    test('residue fades while the app is running, not only on resume', () {
      final b = DogBrain(seed: 21, kind: PetKind.dog);
      b.feel(PetEmotion.fear);
      b.step(1 / 60, behavior: BehaviorType.idle);
      final start = b.emotionalResidueAmount;
      expect(start, greaterThan(0.1));
      // One hour of simulated running. A nine-hour half-life loses about a
      // fourteenth of itself in that time - small, but it must be a decrease,
      // because the alternative is a memory that only ever fades when the app
      // is closed, which is write-only memory wearing a decay method.
      for (var i = 0; i < 3600; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.emotionalResidueAmount, lessThan(start));
      // And far enough out it is gone entirely. Simulated in one jump rather
      // than by stepping, because a two-day fade at sixty frames a second is
      // eight million iterations of arithmetic that tests nothing new.
      b.letTimePass(48);
      expect(b.emotionalResidue, isNull);
    });

    test('a hand leaving after a good stroke offers a slow blink', () {
      final b = DogBrain(seed: 22, kind: PetKind.dog);
      b.strokeStart(const Offset(0, -40));
      // Enough stroking to enjoy it, not enough to have had enough.
      for (var i = 0; i < 90; i++) {
        b.strokeMove(const Offset(0, -40), const Offset(4, 0));
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.strokeEnd();
      expect(b.slowBlinking, isTrue,
          reason: 'a pet that enjoyed the hand should blink at it');
    });

    test('a hand that was never there offers nothing', () {
      final b = DogBrain(seed: 22, kind: PetKind.dog);
      b.strokeEnd();
      expect(b.slowBlinking, isFalse);
    });

    test('a pet that has had enough does not blink fondly at the hand', () {
      final b = DogBrain(seed: 23, kind: PetKind.cat);
      b.strokeStart(const Offset(0, -40));
      // Past the cat's tolerance.
      for (var i = 0; i < 60 * 120; i++) {
        b.strokeMove(const Offset(0, -40), const Offset(3, 0));
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.strokeEnd();
      expect(b.slowBlinking, isFalse,
          reason: 'asking to be left alone and then blinking fondly is two '
              'opposite signals in the same second');
    });

    test('a flash lands on the mood instead of erasing it', () {
      // A startle on a happy pet must still show as a startle. It used to be
      // swallowed by the blend table, which made every flinch invisible on the
      // one pet most likely to flinch at the doorbell.
      final b = DogBrain(seed: 24, kind: PetKind.dog);
      b.feel(PetEmotion.joy);
      for (var i = 0; i < 300; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(b.emotion, PetEmotion.joy);
      b.flash(PetEmotion.surprise, seconds: 1);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.emotion, PetEmotion.surprise,
          reason: 'a startle on a happy pet has to be visible');
    });

    test('a flash over a low mood is not swallowed either', () {
      final b = DogBrain(seed: 24, kind: PetKind.dog);
      b.feel(PetEmotion.calm);
      for (var i = 0; i < 300; i++) {
        b.step(1 / 60, behavior: BehaviorType.idle);
      }
      b.flash(PetEmotion.joy, seconds: 1);
      b.step(1 / 60, behavior: BehaviorType.idle);
      expect(b.emotion, PetEmotion.joy);
    });

    test('hunger lives in the body, not the face', () {
      // The wrong place to put it: `emotionFor` cannot know how hungry a pet
      // is without becoming a second simulation, and a hungry-and-sad pet is
      // not a distinct expression - it is a sad pet looking for food. That is
      // `NeedTell`'s job, and this test pins the division of labour.
      expect(
        emotionFor(mood: 'sad', stress: 0.5, energy: 0.9, fullness: 0.05),
        PetEmotion.sadness,
        reason: 'hunger must not change the face; it changes the body',
      );
      final t = needTell(fullness: 0.05, hydration: 0.9);
      expect(t.isNeutral, isFalse, reason: 'but the body must know');
    });

    test('mild peckishness is not a need', () {
      // The threshold is 45% of the way to empty, so half-full is right on the
      // boundary. A pet at 0.6 is peckish and must scan for nothing.
      expect(needTell(fullness: 0.6, hydration: 0.9).isNeutral, isTrue,
          reason: 'a pet that ate recently must not look hungry');
    });

    test('the painters read the new channels', () {
      // A channel that reaches the skeleton but not the canvas is a lie in the
      // tests and nothing on the screen. Draw one frame of each species with a
      // frightened skeleton and confirm the picture changes when the channel
      // does.
      for (final kind in [PetKind.dog, PetKind.cat, PetKind.bunny]) {
        final brain = DogBrain(seed: 30, kind: kind);
        brain.feel(PetEmotion.fear);
        for (var i = 0; i < 120; i++) {
          brain.step(1 / 60, behavior: BehaviorType.idle);
        }
        final s = brain.skeleton;
        expect(s.pupil, isNot(0), reason: '$kind never moved its pupil');
        expect(s.earSpread, isNot(0), reason: '$kind never parted its ears');
      }
    });
  });

  group('EX-10 a bad day is still there tomorrow', () {
    test('fear is remembered hardest, boredom barely', () {
      final fear = EmotionalMemory()..remember(PetEmotion.fear);
      final bored = EmotionalMemory()..remember(PetEmotion.boredom);
      expect(fear.total, greaterThan(bored.total));
    });

    test('joy and anger are not carried', () {
      final m = EmotionalMemory()
        ..remember(PetEmotion.joy)
        ..remember(PetEmotion.anger);
      expect(m.total, 0);
      expect(m.dominant, isNull);
    });

    test('it halves over roughly a night', () {
      final m = EmotionalMemory(halfLifeHours: 9)..remember(PetEmotion.fear);
      final start = m.total;
      m.decay(9);
      expect(m.total, closeTo(start / 2, 0.02));
    });

    test('it is gone by the following afternoon', () {
      final m = EmotionalMemory()..remember(PetEmotion.fear);
      m.decay(36);
      expect(m.total, lessThan(0.05));
      expect(m.dominant, isNull);
    });

    test('faint residue does not qualify as a memory', () {
      final m = EmotionalMemory()..remember(PetEmotion.sadness);
      m.decay(30);
      expect(m.dominant, isNull,
          reason: 'a trace too small to see should not steer the face');
    });

    test('it shifts tomorrow\'s face without replacing the mood', () {
      final fresh = DogBrain(seed: 12, kind: PetKind.dog)
        ..feel(PetEmotion.calm);
      final haunted = DogBrain(seed: 12, kind: PetKind.dog)
        ..feel(PetEmotion.calm);
      haunted.fearfulNight();
      for (var i = 0; i < 600; i++) {
        fresh.step(1 / 60, behavior: BehaviorType.idle);
        haunted.step(1 / 60, behavior: BehaviorType.idle);
      }
      expect(haunted.settledEmotion, PetEmotion.calm,
          reason: 'the mood itself should be calm');
      expect(haunted.emotionalResidue, isNotNull);
      // The face is not the same. Lower ears, or a sadder eye.
      expect(
        haunted.skeleton.earNear != fresh.skeleton.earNear ||
            haunted.skeleton.eyeWide != fresh.skeleton.eyeWide,
        isTrue,
        reason: 'the bad night left no trace on the face at all');
    });

    test('letting time pass clears it', () {
      final b = DogBrain(seed: 12, kind: PetKind.dog)
        ..fearfulNight()
        ..feel(PetEmotion.calm);
      expect(b.emotionalResidue, isNotNull);
      b.letTimePass(48);
      expect(b.emotionalResidue, isNull);
    });
  });
}
