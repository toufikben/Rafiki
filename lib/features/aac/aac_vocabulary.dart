/// A picture board for saying things without speaking.
///
/// The shape is decided by what a person needs at the moment of needing it,
/// not by what is tidy to store: a small closed vocabulary of words that appear
/// constantly, arranged in a grid large enough to hit with an unsteady hand,
/// and a sentence bar that reads back what has been chosen.
///
/// Deliberately not a keyboard. Typing is slower than pointing for the people
/// this exists for, and it requires spelling, which is the thing being worked
/// around.
///
/// No network, no model, no recording: a board has to work with the phone in
/// aeroplane mode and with nobody's server deciding what a person is allowed to
/// say.
library;

/// What a tile does when tapped.
enum AacTileKind {
  /// Adds its word to the sentence.
  word,

  /// Speaks the sentence and clears it.
  speak,

  /// Removes the last word.
  backspace,

  /// Clears the whole sentence.
  clear,

  /// Opens another board.
  folder,
}

/// One square on a board.
class AacTile {
  const AacTile({
    required this.label,
    required this.symbol,
    this.kind = AacTileKind.word,
    this.target,
    this.said,
    this.colour,
  });

  /// What is printed on the tile. For a word this is also what is spoken, so
  /// the board never shows one word and says another.
  final String label;

  /// A single emoji or a two-letter mark. Emoji rather than drawn icons
  /// because it is legible at any size, already translated by the platform,
  /// and free — and a board with pictures the person cannot recognise is worse
  /// than no pictures at all.
  final String symbol;

  final AacTileKind kind;

  /// The board this opens, for [AacTileKind.folder].
  final String? target;

  /// What to say instead of [label], for a tile whose label is an abbreviation
  /// or a phrasing that reads wrong when spoken.
  final String? said;

  /// An accent colour, so categories are distinguishable at a glance without
  /// reading.
  final int? colour;

  String get spoken => said ?? label;
}

/// One board.
class AacBoard {
  const AacBoard({
    required this.id,
    required this.title,
    required this.tiles,
  });

  final String id;
  final String title;
  final List<AacTile> tiles;
}

/// The boards, in the order a person needs them.
///
/// The first board is the one that answers "I want" and "I feel" — the two
/// things anyone says first — and the rest are reachable in one tap rather than
/// buried in a hierarchy. A board three taps deep is a board nobody uses under
/// stress.
class AacVocabulary {
  const AacVocabulary._();

  static const String home = 'home';

  /// The grid size. Four columns is the smallest that fits a common phrasing
  /// per row and still leaves tiles big enough for an unsteady hand on a
  /// phone; three rows fill a screen without scrolling.
  static const int columns = 4;

  static const List<AacBoard> boards = [
    AacBoard(
      id: home,
      title: 'boardHome',
      tiles: [
        AacTile(label: 'I', symbol: '🙋', colour: 0xFF9BD8FF),
        AacTile(label: 'want', symbol: '👉', colour: 0xFF9BD8FF),
        AacTile(label: 'more', symbol: '➕', colour: 0xFFFFC46B),
        AacTile(label: 'stop', symbol: '✋', colour: 0xFFFF7A6B),
        AacTile(label: 'help', symbol: '🆘', colour: 0xFFFF7A6B),
        AacTile(label: 'yes', symbol: '✅', colour: 0xFF7BE87B),
        AacTile(label: 'no', symbol: '❌', colour: 0xFFFF7A6B),
        AacTile(label: 'finished', symbol: '🏁', colour: 0xFF7BE87B),
        AacTile(
          label: 'food',
          symbol: '🍽️',
          kind: AacTileKind.folder,
          target: 'food',
          colour: 0xFFFFC46B,
        ),
        AacTile(
          label: 'feel',
          symbol: '💛',
          kind: AacTileKind.folder,
          target: 'feel',
          colour: 0xFFFFC46B,
        ),
        AacTile(label: 'please', symbol: '🙏', colour: 0xFF9BD8FF),
        AacTile(label: 'thank you', symbol: '💐', colour: 0xFF7BE87B),
      ],
    ),
    AacBoard(
      id: 'food',
      title: 'boardFood',
      tiles: [
        AacTile(label: 'water', symbol: '💧', colour: 0xFF9BD8FF),
        AacTile(label: 'milk', symbol: '🥛'),
        AacTile(label: 'bread', symbol: '🍞'),
        AacTile(label: 'rice', symbol: '🍚'),
        AacTile(label: 'fruit', symbol: '🍎'),
        AacTile(label: 'juice', symbol: '🧃'),
        AacTile(label: 'hot', symbol: '🔥', colour: 0xFFFF7A6B),
        AacTile(label: 'cold', symbol: '🧊', colour: 0xFF9BD8FF),
      ],
    ),
    AacBoard(
      id: 'feel',
      title: 'boardFeel',
      tiles: [
        AacTile(label: 'happy', symbol: '😊', colour: 0xFF7BE87B),
        AacTile(label: 'sad', symbol: '😢', colour: 0xFF9BD8FF),
        AacTile(label: 'tired', symbol: '😴'),
        AacTile(label: 'scared', symbol: '😨', colour: 0xFFFF7A6B),
        AacTile(label: 'angry', symbol: '😠', colour: 0xFFFF7A6B),
        AacTile(label: 'hurt', symbol: '🤕', colour: 0xFFFF7A6B),
        AacTile(label: 'loud', symbol: '🔊'),
        AacTile(label: 'quiet', symbol: '🤫'),
      ],
    ),
  ];

  static AacBoard? boardById(String id) {
    for (final board in boards) {
      if (board.id == id) return board;
    }
    return null;
  }
}

/// What the sentence bar shows, and what it will say.
///
/// Kept apart from any widget so the rules can be tested: a sentence must never
/// start with a space, the bar must never grow without limit, and speaking an
/// empty sentence must be a no-op rather than a silence that looks like a
/// failure.
class AacSentence {
  AacSentence({this.maxWords = 12});

  /// How many words fit before the oldest falls off.
  ///
  /// A limit rather than an error: the person is mid-sentence and telling them
  /// they have used too many words is exactly the wrong moment to add a
  /// problem. Dropping the oldest word keeps the latest intent visible.
  final int maxWords;

  final List<String> _words = [];

  List<String> get words => List.unmodifiable(_words);
  bool get isEmpty => _words.isEmpty;
  int get length => _words.length;

  /// The words, for the bar and for speaking.
  String get text => _words.join(' ');

  void add(String word) {
    final trimmed = word.trim();
    if (trimmed.isEmpty) return;
    _words.add(trimmed);
    if (_words.length > maxWords) _words.removeAt(0);
  }

  /// Removes the last word. Returns whether anything was removed, so a caller
  /// can decide not to make a sound for a tap that did nothing.
  bool backspace() {
    if (_words.isEmpty) return false;
    _words.removeLast();
    return true;
  }

  void clear() => _words.clear();

  /// A sentence worth speaking, or null.
  ///
  /// One word is worth speaking — "help" is a whole sentence. Empty is not, and
  /// returning null rather than an empty string keeps the caller from calling
  /// TTS with nothing and hearing the engine's own silence.
  String? get speakable => _words.isEmpty ? null : _words.join(' ');
}
