import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

/// The simulation already publishes a mood string; the face needs an emotion.
/// This mapping is the only place that decision is made, so it must be total:
/// every mood the needs system or the manual controls can produce lands on
/// exactly one emotion.
void main() {
  group('emotionFor', () {
    test('an excited pet is joy', () {
      expect(emotionFor(mood: 'excited', stress: 0.1), PetEmotion.joy);
    });

    test('a happy pet is joy', () {
      expect(emotionFor(mood: 'happy', stress: 0.1), PetEmotion.joy);
    });

    test('a sad pet is sadness', () {
      expect(emotionFor(mood: 'sad', stress: 0.4), PetEmotion.sadness);
    });

    test('a lonely pet is sadness, not boredom', () {
      expect(emotionFor(mood: 'lonely', stress: 0.3), PetEmotion.sadness);
    });

    test('a pet under real strain is fear', () {
      expect(emotionFor(mood: 'stressed', stress: 0.9), PetEmotion.fear);
    });

    test('a pet that is merely irritated is anger', () {
      expect(emotionFor(mood: 'stressed', stress: 0.6), PetEmotion.anger);
    });

    test('a hungry pet is restless rather than sad', () {
      expect(emotionFor(mood: 'hungry', stress: 0.2), PetEmotion.boredom);
    });

    test('a sleepy pet calms down; the sleeping behaviour does the rest', () {
      expect(emotionFor(mood: 'sleepy', stress: 0.1), PetEmotion.calm);
    });

    test('a neutral pet is calm', () {
      expect(emotionFor(mood: 'neutral', stress: 0.1), PetEmotion.calm);
    });

    test('an unrecognised mood falls back to calm instead of throwing', () {
      expect(emotionFor(mood: 'ecstatic', stress: 0.5), PetEmotion.calm);
      expect(emotionFor(mood: '', stress: 0.5), PetEmotion.calm);
    });

    test('stress alone can frighten a pet whose mood was never written', () {
      expect(emotionFor(mood: 'neutral', stress: 0.95), PetEmotion.fear);
    });
  });

  group('emotion gestures', () {
    test('every emotion has a distinct face signature', () {
      final signatures = PetEmotion.values.map((e) => e.face).toSet();
      expect(
        signatures.length,
        PetEmotion.values.length,
        reason: 'two emotions sharing a face would render identically',
      );
    });

    test('calm is the neutral baseline', () {
      final face = PetEmotion.calm.face;
      expect(face.brow, 0);
      expect(face.mouthCurve, 0);
      expect(face.eyeWide, 0);
      expect(face.tremble, 0);
    });

    test('anger pulls the inner brows down and shuts the mouth tight', () {
      final face = PetEmotion.anger.face;
      expect(face.brow, lessThan(0),
          reason: 'a lowered inner brow is the angry V');
      expect(face.mouthCurve, lessThan(0));
      expect(face.mouthOpen, lessThan(0.2));
    });

    test('sadness raises the inner brows and turns the mouth down', () {
      final face = PetEmotion.sadness.face;
      expect(face.brow, greaterThan(0),
          reason: 'the inner end of the brow lifts in a sad dog');
      expect(face.mouthCurve, lessThan(0));
    });

    test('fear widens the eyes and shakes', () {
      final face = PetEmotion.fear.face;
      expect(face.eyeWide, greaterThan(0.5));
      expect(face.tremble, greaterThan(0.3));
    });

    test('joy turns the mouth up and relaxes the eyes', () {
      final face = PetEmotion.joy.face;
      expect(face.mouthCurve, greaterThan(0));
      expect(face.tremble, 0);
    });

    test('surprise widens the eyes without the fear shake', () {
      final face = PetEmotion.surprise.face;
      expect(face.eyeWide, greaterThan(0.5));
      expect(face.tremble, lessThan(PetEmotion.fear.face.tremble));
    });
  });

  group('emotion sounds', () {
    test('anger answers with a bark', () {
      expect(PetEmotion.anger.voice, PetVocalization.bark);
    });

    test('a startle barks too', () {
      expect(PetEmotion.surprise.voice, PetVocalization.bark);
    });

    test('sadness is a whine, not a bark', () {
      expect(PetEmotion.sadness.voice, PetVocalization.whine);
    });

    test('fear whines', () {
      expect(PetEmotion.fear.voice, PetVocalization.whine);
    });

    test('joy is the happy sound', () {
      expect(PetEmotion.joy.voice, PetVocalization.happy);
    });

    test('a calm or bored pet does not make noise at nothing', () {
      expect(PetEmotion.calm.voice, PetVocalization.none);
      expect(PetEmotion.boredom.voice, PetVocalization.none);
    });
  });
}
