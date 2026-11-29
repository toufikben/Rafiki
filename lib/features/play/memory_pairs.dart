import 'dart:math' as math;

/// One card on the board.
class PairCard {
  PairCard({required this.pairId, required this.emoji});

  /// Two cards share a [pairId]. Not the emoji: two different pairs could
  /// legitimately use the same picture if the bank ever repeats one, and
  /// matching on the picture would then solve both at once.
  final int pairId;
  final String emoji;

  bool matched = false;
}

/// A game of memory pairs that a child can finish in one sitting and cannot
/// lose.
///
/// ## Why it is shaped like this
///
/// The third game in `N-11` had to be a different *kind* of game from fetch
/// (movement) and riddles (language). Memory pairs is visual and short.
///
/// For this app the constraints matter more than the mechanic:
///
/// - **No timer.** A countdown turns a calm game into a test, and the child
///   this app is for is the one a countdown hurts.
/// - **No penalty.** A wrong pair simply turns back over. There is no score to
///   lose, so there is nothing to be anxious about.
/// - **No losing state.** The board only ends one way: every pair found.
/// - **Six pairs, not eight or twelve.** Twelve cards fit a phone without
///   scrolling at 1.6x text scale, and six is short enough to finish.
///
/// The deal is seeded so a test can pin it; production passes a fresh seed.
class MemoryPairs {
  MemoryPairs({math.Random? random, int pairs = 6, List<String>? bank})
      : _random = random ?? math.Random(),
        _pairs = pairs,
        _bank = bank ?? kPairEmoji {
    deal();
  }

  final math.Random _random;
  final int _pairs;
  final List<String> _bank;

  final List<PairCard> cards = <PairCard>[];

  /// Index of the first card of the current turn, or null.
  int? _first;

  /// How many pairs are found. Never decreases.
  int get found => cards.where((c) => c.matched).length ~/ 2;

  bool get isComplete => found == _pairs;

  /// The board, shuffled. Called by the constructor and by [again].
  void deal() {
    cards.clear();
    _first = null;
    final chosen = List<String>.of(_bank)..shuffle(_random);
    final faces = chosen.take(_pairs).toList();
    for (var i = 0; i < faces.length; i++) {
      cards
        ..add(PairCard(pairId: i, emoji: faces[i]))
        ..add(PairCard(pairId: i, emoji: faces[i]));
    }
    cards.shuffle(_random);
  }

  /// Starts a new round on the same board size.
  void again() => deal();

  /// What a tap did, so the screen can animate without guessing.
  TapResult tap(int index) {
    if (index < 0 || index >= cards.length) return TapResult.ignored;
    final card = cards[index];
    if (card.matched) return TapResult.ignored;
    if (_first == index) return TapResult.ignored;

    final first = _first;
    if (first == null) {
      _first = index;
      return TapResult.firstPick;
    }

    final other = cards[first];
    if (other.pairId == card.pairId) {
      card.matched = true;
      other.matched = true;
      _first = null;
      return TapResult.matched;
    }

    _first = null;
    return TapResult.miss;
  }

  /// Which cards are face up: the matched ones plus the pending first pick.
  bool isFaceUp(int index) =>
      index >= 0 &&
      index < cards.length &&
      (cards[index].matched || _first == index);

  /// The pending first pick, for the screen to turn back over on a miss.
  int? get pendingIndex => _first;
}

/// What one tap produced.
enum TapResult { ignored, firstPick, matched, miss }

/// Six pictures, all rendered as emoji because the app ships no image assets.
///
/// Deliberately not animals only: a child who is tired of the pet's species
/// still has something to look at, and the set is unambiguous at small sizes.
const kPairEmoji = <String>['🌙', '⭐', '🌸', '🐢', '🎈', '🍎', '🐟', '🌻'];
