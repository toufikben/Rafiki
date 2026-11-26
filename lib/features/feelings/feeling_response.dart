/// What the animal does when the child names a feeling.
///
/// `AUTISM.md` `AT-13`: a 4-icon check-in that changes nothing except the pet's
/// behaviour — a tense child gets the pet lying down beside them, not the pet
/// asking to play. `PetEmotion` and `settle` already support this; what was
/// missing is the decision, which is this file.
///
/// ## The rule
///
/// The animal responds to the child's state, not to the child's choice. That
/// distinction is the whole feature. A "calm down" button that makes the animal
/// do a calm-down animation is a command with a reward attached; an animal that
/// lies down because the child said they are wound up is co-regulation — the
/// same mechanism the breathing screen already relies on, extended past the one
/// screen that has it.
///
/// ## What it deliberately does not do
///
/// No praise, no "good job telling me", no score. The child said a true thing
/// about themselves and the animal changed how it sits. Anything more turns an
/// act of self-reporting into a performance.
library;

import '../../render/dog/dog_brain.dart';
import '../../render/pet_2d/pet_emotion.dart';
import 'feeling_vocabulary.dart';

/// How the animal settles, and what it feels, for a named feeling.
class FeelingResponse {
  const FeelingResponse({
    required this.posture,
    required this.emotion,
    this.seconds = 45,
  });

  /// How it lies down. `lie` for heavy and tired, `loaf` for tense — a cat sits
  /// compact when it is on guard, and a dog lies with its head up. `sit` is for
  /// the middling states, where the animal stays available without demanding
  /// anything.
  final DogPosture posture;

  /// What its face does. `content` rather than `joy`: the animal is not
  /// celebrating the answer, it is settling beside the child.
  final PetEmotion emotion;

  /// How long the posture holds before the animal resumes its own day.
  ///
  /// Long enough to be company, short enough that the animal does not become
  /// furniture. Forty-five seconds is roughly the length of a breathing round,
  /// which is the thing this is meant to pair with.
  final int seconds;
}

/// The response for [family], or null when the feeling needs no change.
///
/// Null is a real answer. A child who says they are okay does not need the
/// animal to do anything, and making it lie down anyway would teach that
/// "okay" is a state that requires handling.
FeelingResponse? responseFor(String family) => switch (family) {
      // Heavy and tired: down, and staying down.
      'heavy' => const FeelingResponse(
          posture: DogPosture.lie,
          emotion: PetEmotion.content,
          seconds: 90,
        ),
      'tired' => const FeelingResponse(
          posture: DogPosture.lie,
          emotion: PetEmotion.sleepy,
          seconds: 90,
        ),
      // Tense: close, but not flat. A wound-up child is often still watching,
      // and an animal that goes fully limp reads as absent rather than calm.
      'tense' => const FeelingResponse(
          posture: DogPosture.loaf,
          emotion: PetEmotion.calm,
          seconds: 60,
        ),
      // Hungry is not a feeling the animal can answer by settling. It sits and
      // is present, which is the honest limit of what a pet can do about it.
      'hungry' => const FeelingResponse(
          posture: DogPosture.sit,
          emotion: PetEmotion.curious,
          seconds: 30,
        ),
      // Okay and grateful: nothing. See the null contract above.
      _ => null,
    };

/// The response for a word, following the family that holds it.
///
/// A word does not know its own family — the family holds the words — so the
/// lookup goes through the board rather than asking the word. Null when the
/// word is not on the board at all, which is the same "say nothing" answer as a
/// family with no response.
FeelingResponse? responseForWord(FeelingWord word) {
  for (final family in FeelingVocabulary.families) {
    if (family.words.any((w) => w.key == word.key)) {
      return responseFor(family.id);
    }
  }
  return null;
}
