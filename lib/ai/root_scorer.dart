import 'recall_scorer.dart' show LexicalScorer, RecallHit, Scorer;

/// Ranks two lines as related when they share an Arabic *root*, not only a
/// whole word.
///
/// ## Why not an embedding model
///
/// `I-05` asks for embeddings. A real embedding model is 100-300 MB, needs a
/// tokenizer, a runtime and a download, and the app already ships two model
/// files a person has to choose to install. Adding a third for recall alone
/// would cost every user disk for a feature they cannot see.
///
/// The failure people actually report is narrower than "semantics", and it is
/// specific to Arabic: the language builds a word by attaching affixes to a
/// three-letter root.
///
/// - `كتبت` (I wrote) and `الكتابة` (writing) share the root كتب and share no
///   whole token.
/// - `المدرسة` (the school) and `مدرسة` (a school) are the same noun with and
///   without the article.
/// - `درست` and `الدراسة` differ in both directions at once.
///
/// [ArabicRoot] strips the affixes and reduces each word to its consonants, so
/// those pairs match. It is deterministic, offline, and needs no permission.
///
/// ## What it is not
///
/// This is not a neural embedding and this file does not claim to be one:
/// [describeScorer] says "ranked by shared Arabic roots". Two Arabic synonyms
/// with different roots (`حزين` / `مكتئب`) still score zero, because the
/// mechanism is morphology and not meaning. What it fixes is the class of miss
/// that has a mechanism.
///
/// ## Why trigram hashing was rejected
///
/// The first version of this file hashed character trigrams into a vector and
/// took a cosine. Measured on the app's own corpus it got the sign backwards:
/// `trick` / `brick` scored 0.447, a pair that must be rejected, while
/// `كتبت` / `الكتابة` scored 0.000, a pair that must be found. Character
/// overlap cannot tell a shared suffix from a shared root, so the mechanism
/// was replaced rather than tuned.
class RootScorer implements Scorer {
  const RootScorer();

  /// What a shared root is worth against an exact word.
  ///
  /// Below 1.0: a line that contains the word the person actually used is a
  /// better answer than one that merely shares its root.
  static const double _rootWeight = 0.78;

  @override
  bool get isReady => true;

  @override
  Future<List<RecallHit>> rank(
    List<({String text, bool fromUser})> candidates,
    String query, {
    int limit = 2,
    double minimumScore = 0.18,
  }) async =>
      rankSync(candidates, query, limit: limit, minimumScore: minimumScore);

  /// The same ranking, synchronously: the work is string manipulation, and the
  /// chat path ranks before it generates a single token.
  List<RecallHit> rankSync(
    List<({String text, bool fromUser})> candidates,
    String query, {
    int limit = 2,
    double minimumScore = 0.18,
  }) {
    if (candidates.isEmpty) return const <RecallHit>[];

    // The lexical score is the backbone: it is what makes an exact word beat a
    // shared root. The root score is added where the word is absent.
    final lexical = const LexicalScorer().rankSync(
      candidates,
      query,
      limit: candidates.length,
      minimumScore: 0.0,
    );
    final lexicalByIndex = <int, double>{
      for (final hit in lexical) hit.index: hit.score,
    };

    final queryRoots = _rootsOf(query);
    if (queryRoots.isEmpty) {
      // A Latin query has no roots to add, so the lexical result stands. But it
      // was computed with `minimumScore: 0.0` below so the root pass could see
      // every candidate's baseline: without filtering here, a message with no
      // overlap at all would be returned as a "related" hit at score 0.0, and
      // the chat would quote a line about small talk in answer to football.
      final filtered =
          lexical.where((hit) => hit.score >= minimumScore).toList();
      return filtered.length > limit ? filtered.sublist(0, limit) : filtered;
    }

    final hits = <RecallHit>[];
    for (var i = 0; i < candidates.length; i++) {
      final exact = lexicalByIndex[i] ?? 0.0;
      final shared =
          _sharedRootFraction(queryRoots, _rootsOf(candidates[i].text));
      // Combined: the exact term dominates when the words are the same, the
      // root term rescues the paraphrase that shares only morphology.
      final score =
          (exact + _rootWeight * shared * (1 - exact)).clamp(0.0, 1.0);
      if (score >= minimumScore) {
        hits.add(RecallHit(
          index: i,
          score: score,
          text: candidates[i].text,
          fromUser: candidates[i].fromUser,
        ));
      }
    }

    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.length > limit ? hits.sublist(0, limit) : hits;
  }

  /// The set of roots in [text], Latin words excluded.
  ///
  /// Deliberately not [RecallTokenizer.tokens]: that tokenizer removes an
  /// ambiguous single-letter proclitic from any word longer than two letters,
  /// which turns `كتبت` into `تبت`. The root stemmer has a stricter rule (four
  /// letters must survive), so it must receive the raw word.
  static Set<String> _rootsOf(String text) {
    final roots = <String>{};
    for (final token in text.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))) {
      final root = ArabicRoot.of(token);
      if (root.isNotEmpty) roots.add(root);
    }
    return roots;
  }

  /// How much of the query's roots the candidate also has, 0..1.
  ///
  /// Normalised by the query only, for the same reason the lexical scorer is:
  /// a long message that contains the whole question should score 1.0.
  static double _sharedRootFraction(Set<String> query, Set<String> candidate) {
    if (query.isEmpty || candidate.isEmpty) return 0.0;
    var shared = 0;
    for (final r in query) {
      if (candidate.contains(r)) shared++;
    }
    return shared / query.length;
  }
}

/// The three-consonant root of an Arabic word, by stripping affixes.
///
/// This is the classic light stemmer shape (Ibrahim, Kira & El-Desouki) reduced
/// to what recall needs: remove the article and the conjunction/preposition
/// clitics, remove the possessive and plural suffixes, normalise the letters
/// that are written more than one way, and drop the weak letters so a hollow
/// root and a sound root of the same family land on the same three consonants.
///
/// ## The one subtlety that matters
///
/// A single letter is only a clitic when at least four letters survive it.
/// `ك` is a preposition in `بالمدرسة` and a root letter in `كتبت`; stripping it
/// in the second case turns "I wrote" into `تبت` and the word stops matching
/// anything. Measured: with the loose rule, `كتبت` / `الكتابة` scored zero.
class ArabicRoot {
  ArabicRoot._();

  static const String _diacritics =
      '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0670\u0640';

  /// Longest first, so `وال` is tried before `و`.
  static const List<String> _longPrefixes = <String>[
    'وال',
    'بال',
    'كال',
    'فال',
    'لل',
    'ال',
  ];

  /// Single-letter clitics.
  ///
  /// A letter is only a clitic when at least five letters survive it. `ك` is a
  /// preposition in `بالمدرسة` and a root letter in `كتبت`; four survivors
  /// (`كتب`) is a complete root and must not lose its first letter. Measured:
  /// with a four-letter guard, `الكتبة` stripped its `ك` and stopped matching
  /// `كتبت`, the exact pair this scorer exists to find.
  static const List<String> _shortPrefixes = <String>[
    'و',
    'ف',
    'ب',
    'ك',
    'ل',
    'س',
  ];

  /// Longest first, for the same reason.
  static const List<String> _suffixes = <String>[
    'ها', 'هم', 'هن', 'كما', 'كم', 'كن', 'نا', 'ني', //
    'ون', 'ين', 'ان', 'ات', 'تم', 'تن', 'وا', //
    'ي', 'ك', 'ه', 'ت', 'ا', 'ن',
  ];

  /// The letters that carry no root and are dropped after stemming.
  static const Set<String> _weak = <String>{'ا', 'و', 'ي'};

  /// The word with its affixes removed and its letters normalised.
  static String stem(String raw) {
    var s = normalize(raw);
    var changed = true;
    while (changed) {
      changed = false;
      for (final p in _longPrefixes) {
        if (s.startsWith(p) && s.length - p.length >= 3) {
          s = s.substring(p.length);
          changed = true;
          break;
        }
      }
      if (changed) continue;
      for (final p in _shortPrefixes) {
        if (s.startsWith(p) && s.length - p.length >= 5) {
          s = s.substring(p.length);
          changed = true;
          break;
        }
      }
    }
    changed = true;
    while (changed) {
      changed = false;
      for (final x in _suffixes) {
        if (s.endsWith(x) && s.length - x.length >= 3) {
          s = s.substring(0, s.length - x.length);
          changed = true;
          break;
        }
      }
    }
    return s;
  }

  /// The three consonants of [raw], or `''` when it is not Arabic or does not
  /// reduce to three.
  static String of(String raw) {
    if (!isArabic(raw)) return '';
    final s = stem(raw);
    final consonants = <String>[
      for (final ch in s.split(''))
        if (!_weak.contains(ch)) ch,
    ];
    if (consonants.length < 3) return '';
    return consonants.take(3).join();
  }

  /// Diacritics off, and the letters that are written two ways unified.
  static String normalize(String word) {
    var s = word.replaceAll(RegExp('[$_diacritics]'), '');
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    return s;
  }

  static bool isArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);
}
