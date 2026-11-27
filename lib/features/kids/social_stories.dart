/// Social stories: what happens, told the same way every time.
///
/// A social story exists to make a situation predictable before it happens. The
/// whole value is that it is *identical* on every reading — a child who has been
/// told twice that the nurse looks at their arm can rely on it the third time.
///
/// That single requirement rules out the obvious implementation. Every other
/// text in this app that is not a label comes from the model, and a model asked
/// the same question twice answers twice differently. A story that rewords
/// itself is not a story; it is a conversation about a story. So there is no
/// model anywhere in this file, no network, and no randomness: the sentences are
/// constants, and the same tap sequence produces the same words in the same
/// order on every device, every day, offline.
///
/// The shape is fixed on purpose:
///
/// - **One picture and one sentence per card.** Two sentences on a card is a
///   paragraph, and a paragraph is what the person this is for cannot hold.
/// - **Four or five cards.** Long enough to carry a sequence, short enough to
///   finish before attention does.
/// - **No score, no progress, no reward.** Reaching the last card is not an
///   achievement and is not counted. The same rule as the routine strip.
/// - **The last card is the good part.** A story that ends on the hard moment
///   leaves the hard moment as the last thing said.
library;

/// One card: a picture and a sentence, and nothing else.
class StoryCard {
  const StoryCard({required this.symbol, required this.text});

  /// A single emoji, for the same reasons the AAC board and the routine strip
  /// use them: legible at any size, translated by the platform, free, and not
  /// dependent on an asset that can fail to load.
  final String symbol;

  /// The sentence, as an l10n key rather than a literal.
  ///
  /// Stored as a key so the Arabic version is a translation of the *same*
  /// sentence rather than a second story that drifted from this one. The screen
  /// resolves it; this file stays free of Flutter so the sequence can be tested
  /// without a widget.
  final String text;
}

/// A story: a title and its cards, in order.
class SocialStory {
  const SocialStory({
    required this.id,
    required this.title,
    required this.cards,
  });

  /// Stable id, never shown. Used for the list and for tests.
  final String id;

  /// The l10n key for the title.
  final String title;

  final List<StoryCard> cards;

  /// True when this story is shaped like a story.
  ///
  /// Checked by a test rather than trusted: a three-card story and a nine-card
  /// story are both written by hand in the list below, and the length is the
  /// part most likely to be got wrong when one is added.
  bool get isWellFormed => cards.length >= 4 && cards.length <= 5;
}

/// The stories, in the order they are offered.
///
/// Chosen by what actually happens to the people this app is for, not by what
/// makes a tidy catalogue: a blood test, a plan that changes without warning,
/// arriving somewhere new, and waiting for a turn. Each one is a situation where
/// knowing the order of events is the difference between a hard ten minutes and
/// an impossible one.
class SocialStories {
  const SocialStories._();

  static const List<SocialStory> all = [
    // The classic: a needle. It is four cards because the sequence has four
    // beats and because the last one has to be the plaster, not the needle.
    SocialStory(
      id: 'bloodTest',
      title: 'storyBloodTest',
      cards: [
        StoryCard(symbol: '🚪', text: 'storyBloodTest1'),
        StoryCard(symbol: '🪑', text: 'storyBloodTest2'),
        StoryCard(symbol: '💉', text: 'storyBloodTest3'),
        StoryCard(symbol: '🩹', text: 'storyBloodTest4'),
      ],
    ),
    // A change of plan. The card that matters is the third: the feeling is
    // named and allowed, and it is not corrected. Being told a feeling is wrong
    // is how a story about flexibility teaches the opposite.
    SocialStory(
      id: 'planChanged',
      title: 'storyPlanChanged',
      cards: [
        StoryCard(symbol: '📋', text: 'storyPlanChanged1'),
        StoryCard(symbol: '🔀', text: 'storyPlanChanged2'),
        StoryCard(symbol: '😣', text: 'storyPlanChanged3'),
        StoryCard(symbol: '🧭', text: 'storyPlanChanged4'),
        StoryCard(symbol: '🏠', text: 'storyPlanChanged5'),
      ],
    ),
    // Arriving somewhere new. Five cards, because the waiting is the part that
    // needs saying: "I wait" is the sentence an adult forgets to say out loud.
    SocialStory(
      id: 'newPlace',
      title: 'storyNewPlace',
      cards: [
        StoryCard(symbol: '🚗', text: 'storyNewPlace1'),
        StoryCard(symbol: '🚸', text: 'storyNewPlace2'),
        StoryCard(symbol: '🙋', text: 'storyNewPlace3'),
        StoryCard(symbol: '⏳', text: 'storyNewPlace4'),
        StoryCard(symbol: '🧸', text: 'storyNewPlace5'),
      ],
    ),
    // Waiting for a turn. The point is that the waiting has an end that can be
    // seen, which is the same idea as the routine strip's shrinking bar.
    SocialStory(
      id: 'myTurn',
      title: 'storyMyTurn',
      cards: [
        StoryCard(symbol: '🧩', text: 'storyMyTurn1'),
        StoryCard(symbol: '✋', text: 'storyMyTurn2'),
        StoryCard(symbol: '👀', text: 'storyMyTurn3'),
        StoryCard(symbol: '🔔', text: 'storyMyTurn4'),
      ],
    ),
  ];

  /// The story with [id], or null. Null rather than a default, so a caller that
  /// asked for one that no longer exists finds out instead of being shown a
  /// different story under the same name.
  static SocialStory? byId(String id) {
    for (final story in all) {
      if (story.id == id) return story;
    }
    return null;
  }
}
