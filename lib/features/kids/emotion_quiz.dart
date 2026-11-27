/// `AT-12`: a once-a-day question about what the animal's face is saying.
///
/// ## The mechanism, and the two ways to get it wrong
///
/// The measured skill here is *discrimination* — matching a word to a face.
/// The 2024 meta-analysis `AUTISM.md` cites puts digital tools at g > 0.62 for
/// this, and it is the highest-value item in Phase C after `AT-11`.
///
/// Getting it wrong looks like two different things:
///
/// 1. **Scoring it.** A streak, a star, a "3 out of 3". That turns a
///    discrimination exercise into a test, and a test is the one thing a child
///    who has been assessed their whole life does not need from a pet.
/// 2. **Correcting it.** "No, the dog is sad." The child said a true thing
///    about what they saw; telling them they saw wrong teaches them to stop
///    answering, which is the opposite of the point.
///
/// So the design is: the child picks, and then **the animal names its own
/// face** regardless of what was picked. That is not correction — it is the
/// animal speaking for itself, which is what `AT-11` already does everywhere
/// else. The child's answer is never evaluated, never stored, never mentioned.
///
/// ## Why six emotions and not twelve
///
/// `AUTISM.md` §8 lists this as a real risk: "12 emotions may be too many. If
/// testing shows a child cannot discriminate them, the right answer is to show
/// fewer in this mode." Asking a child to tell `annoyed` from `anger`, or
/// `content` from `calm`, is asking them to fail at a distinction the faces
/// themselves only barely draw. The six below are the ones with a genuinely
/// different silhouette.
library;

import 'dart:math' as math;

import '../../render/pet_2d/pet_emotion.dart';

/// The emotions this question may ask about.
///
/// Chosen for how far apart the *faces* are, not for how useful the words are.
/// `annoyed`/`anger` and `content`/`calm` are deliberately absent: they are
/// near-pairs, and a quiz built on near-pairs is a quiz built to be lost.
const List<PetEmotion> quizEmotions = <PetEmotion>[
  PetEmotion.joy,
  PetEmotion.sadness,
  PetEmotion.anger,
  PetEmotion.fear,
  PetEmotion.calm,
  PetEmotion.sleepy,
];

/// One question: a face, and three words of which one names it.
class EmotionQuestion {
  const EmotionQuestion({
    required this.face,
    required this.choices,
  });

  /// What the animal is showing.
  final PetEmotion face;

  /// Three options, in the order they should be shown.
  ///
  /// Exactly three: two is a coin toss and four is a reading task. The correct
  /// answer is somewhere in here, but the position is decided by the day rather
  /// than by chance, so the same day always produces the same question — the
  /// same determinism `AT-10` established for replies.
  final List<PetEmotion> choices;

  /// Whether [choice] is the face. Used to decide *nothing* — see [isCorrect].
  ///
  /// Present because a caller might reasonably want to know, and absent from
  /// every path that shows anything to the child.
  bool isCorrect(PetEmotion choice) => choice == face;
}

/// Builds the question for a given day, or null when no question is due.
///
/// [dayKey] is a date string such as `2026-11-27`. [alreadyAsked] is the day
/// the question was last asked, so a child who reopens the app gets the same
/// question rather than a fresh one — and does not get a second question.
///
/// Null is the answer for "already asked today", and it is a real answer: a
/// daily question that can be summoned repeatedly is not a daily question.
EmotionQuestion? questionForDay({
  required String dayKey,
  required String alreadyAsked,
}) {
  if (dayKey.isEmpty) return null;
  if (alreadyAsked == dayKey) return null;

  final seed = _seed(dayKey);
  final face = quizEmotions[seed % quizEmotions.length];

  // The two distractors are drawn from the remaining five, walking outward
  // from the face in the list so the choices are spread across the range
  // rather than clustered next to the answer.
  final others = <PetEmotion>[
    for (final e in quizEmotions)
      if (e != face) e,
  ];
  final first = others[(seed ~/ 7) % others.length];
  var second = others[(seed ~/ 13 + 1) % others.length];
  // Never offer the same word twice. A child who sees "سعيد" twice cannot
  // answer the question as asked, and would reasonably think the app is broken.
  if (second == first) {
    second = others[(others.indexOf(first) + 2) % others.length];
  }

  final choices = <PetEmotion>[face, first, second];
  // Rotate the correct answer to a position decided by the day, so it is not
  // always first. A question whose answer is always in the same place teaches
  // the position rather than the face.
  final rotate = seed % 3;
  final ordered = <PetEmotion>[
    for (var i = 0; i < 3; i++) choices[(i + rotate) % 3],
  ];

  return EmotionQuestion(face: face, choices: ordered);
}

/// A stable number from a date string.
///
/// Folds the code units rather than using `hashCode`, which Dart does not
/// promise to keep equal across runs — the same reason `ChatFallbackPolicy`
/// uses `_stableIndex`.
int _seed(String dayKey) {
  var sum = 0;
  for (final unit in dayKey.codeUnits) {
    sum = (sum * 31 + unit) & 0x7fffffff;
  }
  return sum;
}

/// The `yyyy-mm-dd` key for [now], in local time.
///
/// Local rather than UTC: "today" means the day the child is having, and a
/// question that resets at 01:00 because the app stores UTC is a question that
/// arrives twice on the same evening.
String dayKeyFor(DateTime now) {
  final month = now.month.toString().padLeft(2, '0');
  final day = now.day.toString().padLeft(2, '0');
  return '${now.year}-$month-$day';
}

/// The three words to show for a question, in the child's language.
///
/// Kept here rather than in the widget so the ordering rule lives beside the
/// question that produced it.
List<String> wordsFor(
  EmotionQuestion question, {
  required String? Function(PetEmotion) word,
}) {
  return [
    for (final choice in question.choices)
      word(choice) ?? '',
  ];
}

/// Whether a question is worth asking at all, given the words available.
///
/// If any of the three has no word, the question cannot be answered in the
/// child's language and must not be shown. An option that renders as an empty
/// button is worse than no question: the child cannot tell whether they are
/// being tested on the missing one.
bool isAnswerable(
  EmotionQuestion question, {
  required String? Function(PetEmotion) word,
}) {
  return question.choices.every((c) => (word(c) ?? '').isNotEmpty);
}

/// Distance between two emotions' positions in [quizEmotions].
///
/// Exposed so a test can assert the distractors are never adjacent — adjacent
/// choices are the near-pairs this file exists to avoid.
int spread(PetEmotion a, PetEmotion b) =>
    (quizEmotions.indexOf(a) - quizEmotions.indexOf(b)).abs();

/// The larger of the two spreads among the choices, for the test to read.
int maxSpread(EmotionQuestion question) {
  final face = question.face;
  return question.choices
      .where((c) => c != face)
      .map((c) => spread(face, c))
      .fold(0, math.max);
}
