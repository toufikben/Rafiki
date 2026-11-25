/// Naming what you feel, in words you can find.
///
/// The diary already stores a mood as a number 0..4. A number is not a feeling:
/// "3" is not something anyone can say out loud, and a scale from bad to good
/// tells a person nothing about *which* way they feel bad. This adds the words
/// and the shades underneath them, and keeps the number so the two agree.
///
/// Deliberately separate from the animal. The pet can react to a named feeling
/// later, but the naming itself is the useful part and it has to work on the
/// bad days, when the animal is the last thing a person wants.
library;

/// One feeling, as a person would say it.
class FeelingWord {
  const FeelingWord({
    required this.key,
    required this.symbol,
    this.needs = const [],
  });

  /// The ARB key for the word. Stored as a key rather than as text so the
  /// feeling is one concept with two spellings, not two concepts.
  final String key;

  /// The face. Chosen for recognisability at a glance, since the point of the
  /// board is that it can be used without reading.
  final String symbol;

  /// What this feeling usually needs. Empty when there is nothing honest to
  /// offer — "sad" is not fixed by a drink of water, and pretending otherwise
  /// is the thing that makes these screens feel like they are not listening.
  final List<FeelingNeed> needs;
}

/// A thing that sometimes helps, offered as a suggestion rather than a fix.
enum FeelingNeed {
  water,
  rest,
  quiet,
  company,
  air,
  food,
  talk,
  move,
}

/// A group of feelings that belong together.
///
/// Grouping by *energy and pleasantness* rather than by cause: a person in the
/// middle of a feeling can tell whether it is heavy or agitated, and usually
/// cannot tell why.
class FeelingFamily {
  const FeelingFamily({
    required this.id,
    required this.key,
    required this.colour,
    required this.words,
  });

  final String id;
  final String key;
  final int colour;
  final List<FeelingWord> words;
}

/// The vocabulary, in the order a person is likely to need it.
///
/// Eight families, four words each. Not a taxonomy — a map small enough to
/// scan in a few seconds and complete enough that nobody has to say "none of
/// these" and give up.
class FeelingVocabulary {
  const FeelingVocabulary._();

  static const List<FeelingFamily> families = [
    FeelingFamily(
      id: 'heavy',
      key: 'feelingHeavy',
      colour: 0xFF8FA8C8,
      words: [
        FeelingWord(
          key: 'feelingSad',
          symbol: '😢',
          needs: [FeelingNeed.company, FeelingNeed.talk],
        ),
        FeelingWord(
          key: 'feelingLonely',
          symbol: '🫂',
          needs: [FeelingNeed.company, FeelingNeed.talk],
        ),
        FeelingWord(
          key: 'feelingEmpty',
          symbol: '🕳️',
          needs: [FeelingNeed.company],
        ),
        FeelingWord(
          key: 'feelingHurt',
          symbol: '💔',
          needs: [FeelingNeed.talk, FeelingNeed.rest],
        ),
      ],
    ),
    FeelingFamily(
      id: 'tense',
      key: 'feelingTense',
      colour: 0xFFE08A6B,
      words: [
        FeelingWord(
          key: 'feelingAnxious',
          symbol: '😰',
          needs: [FeelingNeed.air, FeelingNeed.quiet],
        ),
        FeelingWord(
          key: 'feelingAngry',
          symbol: '😠',
          needs: [FeelingNeed.air, FeelingNeed.move],
        ),
        FeelingWord(
          key: 'feelingOverwhelmed',
          symbol: '🌊',
          needs: [FeelingNeed.quiet, FeelingNeed.rest],
        ),
        FeelingWord(
          key: 'feelingScared',
          symbol: '😨',
          needs: [FeelingNeed.company, FeelingNeed.quiet],
        ),
      ],
    ),
    FeelingFamily(
      id: 'tired',
      key: 'feelingTired',
      colour: 0xFF9C8FC4,
      words: [
        FeelingWord(
          key: 'feelingExhausted',
          symbol: '🪫',
          needs: [FeelingNeed.rest, FeelingNeed.water],
        ),
        FeelingWord(
          key: 'feelingSleepy',
          symbol: '😴',
          needs: [FeelingNeed.rest],
        ),
        FeelingWord(
          key: 'feelingNumb',
          symbol: '😐',
          needs: [FeelingNeed.rest, FeelingNeed.company],
        ),
        FeelingWord(
          key: 'feelingRestless',
          symbol: '🌀',
          needs: [FeelingNeed.move, FeelingNeed.air],
        ),
      ],
    ),
    FeelingFamily(
      id: 'hungry',
      key: 'feelingBody',
      colour: 0xFFC4A67C,
      words: [
        FeelingWord(
          key: 'feelingHungry',
          symbol: '🍽️',
          needs: [FeelingNeed.food],
        ),
        FeelingWord(
          key: 'feelingThirsty',
          symbol: '💧',
          needs: [FeelingNeed.water],
        ),
        FeelingWord(
          key: 'feelingHot',
          symbol: '🥵',
          needs: [FeelingNeed.water, FeelingNeed.quiet],
        ),
        FeelingWord(
          key: 'feelingCold',
          symbol: '🥶',
          needs: [FeelingNeed.rest],
        ),
      ],
    ),
    FeelingFamily(
      id: 'okay',
      key: 'feelingOkay',
      colour: 0xFF7BC4A0,
      words: [
        FeelingWord(
          key: 'feelingCalm',
          symbol: '🌿',
          needs: [],
        ),
        FeelingWord(
          key: 'feelingOkay',
          symbol: '🙂',
          needs: [],
        ),
        FeelingWord(
          key: 'feelingGrateful',
          symbol: '💛',
          needs: [],
        ),
        FeelingWord(
          key: 'feelingHopeful',
          symbol: '🌱',
          needs: [],
        ),
      ],
    ),
  ];

  /// Every word in the vocabulary, flattened.
  static Iterable<FeelingWord> get allWords =>
      families.expand((family) => family.words);

  static FeelingFamily? familyOf(String wordKey) {
    for (final family in families) {
      for (final word in family.words) {
        if (word.key == wordKey) return family;
      }
    }
    return null;
  }

  /// The families worth offering after a named feeling.
  ///
  /// A suggestion and nothing more: an empty list is a real answer, and so is
  /// a single glass of water. The screen offers these as buttons a person may
  /// ignore, never as a prescription.
  static List<FeelingNeed> needsFor(String wordKey) {
    for (final word in allWords) {
      if (word.key == wordKey) return word.needs;
    }
    return const [];
  }
}

/// One naming: what was chosen and when.
///
/// Kept in memory only. The diary keeps the mood number it already keeps, and
/// a second store of the same moment would be two places to keep in step — the
/// exact drift that makes an app's history untrustworthy.
class FeelingNote {
  const FeelingNote({
    required this.wordKey,
    required this.at,
    this.needs = const [],
    this.note = '',
  });

  final String wordKey;
  final DateTime at;
  final List<FeelingNeed> needs;

  /// What the person typed, if anything. Always optional: forcing a sentence
  /// out of someone who just told you they feel awful is the wrong trade.
  final String note;

  /// The mood number the diary uses, derived rather than asked twice.
  ///
  /// Mapped from the family rather than from the word, because the families
  /// are ordered by how the day went and the individual words are not: "angry"
  /// and "grateful" are both intense, and calling one better than the other
  /// would be a judgement the app has no business making.
  int get moodValue => switch (FeelingVocabulary.familyOf(wordKey)?.id) {
        'heavy' => 0,
        'tense' => 1,
        'tired' => 2,
        'hungry' => 2,
        'okay' => 4,
        _ => 3,
      };
}
