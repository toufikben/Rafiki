/// The pet's own word for its own face.
///
/// `AUTISM.md` `AT-11`: the app already renders twelve emotions legibly through
/// a nine-channel face. What it never did was *name* them. A face a child can
/// read is a picture; a face with a word beside it is a labelling scaffold —
/// the child sees the shape, hears the word, and the pairing is the thing that
/// transfers. That is the mechanism, and it is why this is worth building
/// rather than decorating.
///
/// ## Why the word comes from the pet, not from a label
///
/// "I feel calm" rather than "Calm". The first is a sentence a person can copy
/// into their own mouth; the second is a caption on a diagram. The whole point
/// is the child borrowing the phrase, so the phrase has to be in the first
/// person and in the pet's voice.
///
/// ## What is deliberately absent
///
/// No intensity scale, no "very", no exclamation. Twelve words, one per
/// emotion, the same twelve every time. A child learning to name a feeling is
/// not served by the word changing to keep it interesting.
library;

import '../../render/pet_2d/pet_emotion.dart';

/// The words, in both languages, keyed by the emotion they name.
///
/// Kept as plain data rather than as ARB keys because these are not UI strings
/// that a translator should rewrite: they are the labels of a fixed set of
/// internal states, and a reworded one would silently stop matching the face it
/// describes. `emotion_words_test.dart` asserts every `PetEmotion` has an entry
/// in both languages, so adding a thirteenth emotion forces a decision here
/// rather than producing a silent blank.
class EmotionWords {
  const EmotionWords._();

  /// English: "I feel …" with the adjective filled in.
  static const Map<PetEmotion, String> english = {
    PetEmotion.calm: 'I feel calm',
    PetEmotion.joy: 'I feel happy',
    PetEmotion.anger: 'I feel angry',
    PetEmotion.sadness: 'I feel sad',
    PetEmotion.fear: 'I feel scared',
    PetEmotion.surprise: 'I feel surprised',
    PetEmotion.boredom: 'I feel bored',
    PetEmotion.sleepy: 'I feel sleepy',
    PetEmotion.content: 'I feel content',
    PetEmotion.annoyed: 'I feel annoyed',
    PetEmotion.curious: 'I feel curious',
    PetEmotion.proud: 'I feel proud',
  };

  /// Arabic. Written in the masculine because the default pet is male and a
  /// mismatched ending is worse than a generic one; `arabicFor` switches the
  /// ending for a female pet rather than leaving a male adjective on a female
  /// animal.
  static const Map<PetEmotion, String> arabicMale = {
    PetEmotion.calm: 'أشعر بالهدوء',
    PetEmotion.joy: 'أشعر بالفرح',
    PetEmotion.anger: 'أشعر بالغضب',
    PetEmotion.sadness: 'أشعر بالحزن',
    PetEmotion.fear: 'أشعر بالخوف',
    PetEmotion.surprise: 'أشعر بالدهشة',
    PetEmotion.boredom: 'أشعر بالملل',
    PetEmotion.sleepy: 'أشعر بالنعاس',
    PetEmotion.content: 'أشعر بالرضا',
    PetEmotion.annoyed: 'أشعر بالانزعاج',
    PetEmotion.curious: 'أشعر بالفضول',
    PetEmotion.proud: 'أشعر بالفخر',
  };

  /// The same lines for a female pet.
  ///
  /// These are not decorations of the male set: Arabic adjectives agree with
  /// the noun, so `أشعر بالهدوء` works for either but `أشعر بالفرح` becomes
  /// `أشعر بالفرحة`, and a female animal saying the masculine form reads as a
  /// typo to any native speaker. The app already tracks `pet.gender` for
  /// exactly this reason elsewhere.
  static const Map<PetEmotion, String> arabicFemale = {
    PetEmotion.calm: 'أشعر بالهدوء',
    PetEmotion.joy: 'أشعر بالفرحة',
    PetEmotion.anger: 'أشعر بالغضب',
    PetEmotion.sadness: 'أشعر بالحزن',
    PetEmotion.fear: 'أشعر بالخوف',
    PetEmotion.surprise: 'أشعر بالدهشة',
    PetEmotion.boredom: 'أشعر بالملل',
    PetEmotion.sleepy: 'أشعر بالنعاس',
    PetEmotion.content: 'أشعر بالرضا',
    PetEmotion.annoyed: 'أشعر بالانزعاج',
    PetEmotion.curious: 'أشعر بالفضول',
    PetEmotion.proud: 'أشعر بالفخر',
  };

  /// The line for [emotion], or null when this emotion has no word yet.
  ///
  /// Null rather than a fallback to "I feel calm": a wrong label on a face is
  /// worse than no label, because the child would learn the wrong pairing and
  /// the app would look confident while being wrong.
  static String? forEmotion(
    PetEmotion emotion, {
    required bool arabic,
    bool female = false,
  }) {
    if (arabic) {
      return (female ? arabicFemale : arabicMale)[emotion];
    }
    return english[emotion];
  }

  /// Every emotion that has a word in both languages.
  static Set<PetEmotion> get covered => english.keys
      .where((e) => arabicMale.containsKey(e) && arabicFemale.containsKey(e))
      .toSet();
}
