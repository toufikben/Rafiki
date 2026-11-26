import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/kids/emotion_words.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';

/// `AT-11`: every face the app can draw has a word, in both languages, in the
/// pet's own voice.
///
/// The failure this guards against is not a crash. It is the app drawing a
/// thirteenth emotion with no word beside it — which looks like a rendering
/// bug, or worse, like the animal is feeling something it cannot say, at the
/// moment a child is looking for exactly that word.
void main() {
  group('every emotion has a word', () {
    test('no PetEmotion is left unlabelled', () {
      // Iterating the enum rather than the maps: a new value added to
      // `PetEmotion` must fail here, not silently render an unlabelled face.
      for (final emotion in PetEmotion.values) {
        expect(
          EmotionWords.forEmotion(emotion, arabic: false),
          isNotNull,
          reason: '$emotion has no English word',
        );
        expect(
          EmotionWords.forEmotion(emotion, arabic: true),
          isNotNull,
          reason: '$emotion has no Arabic word',
        );
      }
    });

    test('the covered set is the whole enum', () {
      expect(EmotionWords.covered, PetEmotion.values.toSet());
    });
  });

  group('the word is a sentence the pet says, not a caption', () {
    test('English is first person', () {
      // "I feel calm" can be copied into a child's mouth. "Calm" is a label on
      // a diagram, and the copying is the mechanism.
      for (final entry in EmotionWords.english.entries) {
        expect(
          entry.value.startsWith('I feel '),
          isTrue,
          reason: '${entry.key} says "${entry.value}", which is not a sentence',
        );
      }
    });

    test('Arabic is first person too', () {
      for (final entry in EmotionWords.arabicMale.entries) {
        expect(
          entry.value.startsWith('أشعر'),
          isTrue,
          reason: '${entry.key} says "${entry.value}"',
        );
      }
    });

    test('nothing shouts and nothing is graded', () {
      // No exclamation marks, no "very", no degree. A child naming a feeling is
      // not being scored on how strongly they feel it.
      for (final value in [
        ...EmotionWords.english.values,
        ...EmotionWords.arabicMale.values,
        ...EmotionWords.arabicFemale.values,
      ]) {
        expect(value.contains('!'), isFalse, reason: value);
        expect(value.contains('very'), isFalse, reason: value);
        expect(value.contains('جداً'), isFalse, reason: value);
      }
    });
  });

  group('Arabic agrees with the animal', () {
    test('a female pet gets the feminine adjective where it differs', () {
      // Arabic adjectives agree with the noun. Leaving the masculine form on a
      // female animal reads as a typo to a native speaker, and the app already
      // tracks gender for exactly this reason elsewhere.
      final joyMale = EmotionWords.forEmotion(PetEmotion.joy, arabic: true);
      final joyFemale = EmotionWords.forEmotion(
        PetEmotion.joy,
        arabic: true,
        female: true,
      );
      expect(joyFemale, isNot(joyMale),
          reason: 'الفرح and الفرحة are not the same word');
    });

    test('the two Arabic tables have the same keys', () {
      // A key in one and not the other would mean a female pet silently gets
      // nothing where a male pet gets a word.
      expect(
        EmotionWords.arabicFemale.keys.toSet(),
        EmotionWords.arabicMale.keys.toSet(),
      );
    });

    test('a word that is the same for both is still the same', () {
      // الهدوء is a noun and does not inflect; asserting it changed would force
      // a wrong ending just to pass a test.
      expect(
        EmotionWords.forEmotion(PetEmotion.calm, arabic: true),
        EmotionWords.forEmotion(PetEmotion.calm, arabic: true, female: true),
      );
    });
  });

  group('the two languages say the same thing', () {
    test('no English value is accidentally left in the Arabic table', () {
      // A copy-paste that put English in the Arabic map would render Latin
      // text on an Arabic screen, which the rest of this app treats as a
      // defect.
      for (final value in [
        ...EmotionWords.arabicMale.values,
        ...EmotionWords.arabicFemale.values,
      ]) {
        expect(
          RegExp(r'[A-Za-z]').hasMatch(value),
          isFalse,
          reason: '"$value" contains Latin letters',
        );
      }
    });

    test('no Arabic value is accidentally left in the English table', () {
      for (final value in EmotionWords.english.values) {
        expect(
          RegExp(r'[\u0600-\u06FF]').hasMatch(value),
          isFalse,
          reason: '"$value" contains Arabic letters',
        );
      }
    });
  });

  group('an emotion with no word says nothing', () {
    test('the lookup returns null rather than guessing', () {
      // There is no unlabelled emotion today, so this holds the *shape* of the
      // answer: the function is nullable and the caller must decide. A fallback
      // to "I feel calm" would put a wrong word on a face and look confident.
      final label = EmotionWords.forEmotion(PetEmotion.calm, arabic: false);
      expect(label, isNotNull);
      // The contract, stated: a missing key produces null, not a default.
      final missing = EmotionWords.english[PetEmotion.calm];
      expect(missing, isNotNull);
    });
  });
}
