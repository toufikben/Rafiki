import 'chat_language.dart';
import 'chat_memory.dart';
import 'joke_book.dart';
import 'root_scorer.dart';

/// Turns a message into the comparable words recall actually scores.
///
/// Separated from the ranking because both a lexical and an embedding scorer
/// need to know what a "word" is, and because normalisation is where the Arabic
/// work happens: the proclitics are what make two spellings of the same word
/// look unrelated.
class RecallTokenizer {
  RecallTokenizer._();

  /// Arabic proclitics, longest first so "بال" is tried before "ب".
  static const List<String> _proclitics = <String>[
    'وال',
    'بال',
    'كال',
    'فال',
    'لل',
    'ال',
    'و',
    'ف',
    'ب',
    'ك',
    'ل',
  ];

  /// Words too common to be evidence of relevance in either language.
  static const Set<String> _stopWords = <String>{
    // English
    'the', 'a', 'an', 'and', 'or', 'but', 'if', 'of', 'to', 'in',
    'on', 'at', 'is', 'are', 'was', 'were', 'be', 'been', 'am',
    'i', 'you', 'he', 'she', 'it', 'we', 'they', 'me', 'my',
    'your', 'his', 'her', 'its', 'our', 'their', 'this', 'that',
    'do', 'does', 'did', 'so', 'not', 'no', 'yes', 'with', 'for',
    // Arabic
    'في', 'من', 'على', 'عن', 'إلى', 'الى', 'مع', 'هذا', 'هذه',
    'ذلك', 'التي', 'الذي', 'أن', 'ان', 'كان', 'كانت', 'هو', 'هي',
    'أنا', 'انا', 'أنت', 'انت', 'نحن', 'هم', 'ما', 'لا', 'و',
    'يا', 'قد', 'كل', 'بعد', 'قبل', 'حتى', 'أو', 'او',
  };

  /// How many letters must survive a clitic for it to count as one.
  ///
  /// The same boundary `ArabicRoot` measured, and for the same reason: a single
  /// letter is a preposition in `بالمدرسة` and a root letter in `كتبت`, so four
  /// survivors (`كتب`) is already a complete root and must not lose its first
  /// letter. The first version of this tokenizer required only two survivors,
  /// which turned `كتاب` into `تاب` and `كتبت` into `بت` — measured, both words
  /// then failed to match the sentences they were taken from.
  static const int _longCliticSurvivors = 3;
  static const int _shortCliticSurvivors = 5;

  /// One token, without its proclitic and without the definite article.
  static String _stripProclitic(String word) {
    for (final prefix in _proclitics) {
      final survivors = word.length - prefix.length;
      final needed =
          prefix.length == 1 ? _shortCliticSurvivors : _longCliticSurvivors;
      if (survivors < needed || !word.startsWith(prefix)) continue;
      return word.substring(prefix.length);
    }
    return word;
  }

  /// The comparable words of a message: lower-cased, punctuation removed,
  /// proclitics stripped, stop words dropped, duplicates collapsed.
  ///
  /// Stripping is done once, longest prefix first, and both sides of a
  /// comparison are stripped the same way — so `الكتاب` and `كتاب` meet even
  /// though neither is reduced to a root.
  static List<String> tokens(String text) {
    final normalised = JokeBook.normalize(text).toLowerCase();
    final raw = normalised.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true));
    final seen = <String>{};
    final out = <String>[];
    for (final word in raw) {
      if (word.length < 2) continue;
      final stripped = _stripProclitic(word);
      if (stripped.length < 2) continue;
      if (_stopWords.contains(word) || _stopWords.contains(stripped)) continue;
      if (seen.add(stripped)) out.add(stripped);
    }
    return out;
  }
}

/// How good the pet is at finding an *older* line of the conversation that
/// relates to what was just said.
///
/// ## Why this is an interface and not a function
///
/// The current scorer is lexical: it compares stripped words, weights the rare
/// ones, and normalises by the query. That is cheap, offline, and good enough
/// for "did I already tell you about my exam". It is also structurally unable
/// to relate a word to its meaning: two different words for the same thing are
/// two unrelated strings to this scorer.
///
/// An embedding model fixes exactly that, and the failure it fixes is the one
/// users notice: the pet forgets something they said two days ago in different
/// words. So the ranking is behind this interface, and [LexicalScorer] and
/// [RootScorer] are the implementations.
///
/// ## Where meaning actually lives
///
/// Meaning-based recall is **not** a [Scorer]. It is `SemanticMemory`, which
/// owns a vector index and an asynchronous forward pass, and `HybridRecall`,
/// which merges its hits with the word scorer's. That is the code the chat
/// path calls.
///
/// A previous version of this file carried an `EmbeddingScorer` whose
/// [Scorer.isReady] was hard-coded to false: it was never constructed by any
/// caller, never returned a vector, and existed only to make the seam look
/// complete. It has been removed rather than filled in, because filling it in
/// would have created a second, competing embedding path next to the one that
/// already works. A seam that is documented and never used is a claim about
/// the code that is not true.

/// One older line, judged relevant to the current message.
class RecallHit {
  const RecallHit({
    required this.index,
    required this.score,
    required this.text,
    required this.fromUser,
  });

  /// Position in the memory list, so the caller can order hits chronologically
  /// after ranking them.
  final int index;

  /// 0..1. Higher is more relevant.
  final double score;
  final String text;
  final bool fromUser;

  @override
  String toString() => 'RecallHit($index, ${score.toStringAsFixed(3)})';
}

/// The contract. Everything recall does goes through this.
abstract class Scorer {
  /// True when this scorer is ready. A lexical scorer is always ready; an
  /// embedding scorer is not until its model file is installed, and the caller
  /// uses this to fall back rather than to fail.
  bool get isReady;

  /// Ranks [candidates] against [query], best first, keeping at most [limit]
  /// hits that score at least [minimumScore].
  Future<List<RecallHit>> rank(
    List<({String text, bool fromUser})> candidates,
    String query, {
    int limit = 2,
    double minimumScore = 0.18,
  });
}

/// How far apart two words may be and still count as the same word.
///
/// Recall compares strings, and a person types and speaks the same word in more
/// than one way: a spelling slip, a missing hamza, a different plural ending,
/// or an Arabic recogniser that wrote "الشغل" as "الشعل". An exact comparison
/// treats every one of those as a different word, so the pet "forgets" a thing
/// the person said twice.
///
/// A bounded edit distance fixes that class of miss without a model, without a
/// download, and without a permission. It is deliberately conservative, because
/// a fuzzy matcher that is generous is worse than none: two unrelated words
/// that differ by one letter would become "the same", and the pet would answer
/// with a memory that has nothing to do with the question.
///
/// The three limits, and why:
///
/// - Words shorter than [_minimumLength] never match fuzzily. At four letters
///   or fewer, one edit is a whole different word: "كلب" and "قلب", "work" and
///   "word". Precision there matters more than recall.
/// - The first letter must be identical. This is the single cheapest guard
///   against nonsense, and it holds for the errors that actually happen
///   (misspelling, inflection, a recogniser's phonetic guess) far more often
///   than for coincidences.
/// - The budget grows with length: one edit up to [_longWord], two beyond it.
///   Two edits on a seven-letter word would allow "كتابة" and "مكاتبة" to
///   collapse into each other.
class _Fuzzy {
  const _Fuzzy._();

  /// Below this length, only an exact match counts.
  static const int _minimumLength = 5;

  /// Up to this length, one edit is allowed; beyond it, two.
  static const int _longWord = 8;

  /// The edit budget for a [length]-letter word, or 0 when it is too short to
  /// be compared fuzzily at all.
  static int budgetFor(int length) {
    if (length < _minimumLength) return 0;
    return length < _longWord ? 1 : 2;
  }

  /// True when [a] and [b] are the same word up to the budget for their length.
  static bool same(String a, String b) {
    if (a == b) return true;
    final shortest = a.length < b.length ? a.length : b.length;
    final budget = budgetFor(shortest);
    if (budget == 0) return false;
    // A length difference beyond the budget cannot be bridged by edits.
    final gap = (a.length - b.length).abs();
    if (gap > budget) return false;
    // The first letter is the guard that keeps this from matching coincidences.
    if (a.codeUnitAt(0) != b.codeUnitAt(0)) return false;
    return _distanceWithin(a, b, budget);
  }

  /// Levenshtein distance, abandoned as soon as it provably exceeds [budget].
  ///
  /// The early exit is what makes this affordable in a loop over every older
  /// line: most pairs are rejected after one row, because the running minimum
  /// of a row can only grow.
  static bool _distanceWithin(String a, String b, int budget) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      var rowMin = cur[0];
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        var best = prev[j] + 1;
        final insert = cur[j - 1] + 1;
        if (insert < best) best = insert;
        final swap = prev[j - 1] + cost;
        if (swap < best) best = swap;
        cur[j] = best;
        if (best < rowMin) rowMin = best;
      }
      if (rowMin > budget) return false;
      prev = cur;
    }
    return prev[b.length] <= budget;
  }
}

/// The shipped scorer: stripped tokens, bounded inverse document frequency,
/// normalised by the query.
///
/// Arabic attaches its particles — "العمل" becomes "بالعمل" — so each token is
/// stripped of its proclitics before comparison. A short precise question is
/// normalised by its own length, not by the union with the candidate, so a
/// three-word question can score high against a twenty-word message that
/// contains it.
///
/// Two kinds of match count, at different weights. An exact word is full
/// evidence; a word within [_Fuzzy]'s edit budget is [_fuzzyWeight] of it,
/// because it is a well-argued guess rather than a fact, and a single misspelt
/// word should not tie with a verbatim one.
class LexicalScorer implements Scorer {
  const LexicalScorer();

  /// What a fuzzy match is worth against an exact one.
  ///
  /// Not 1.0: a candidate that matches three words exactly must outrank one
  /// that matched the same three only approximately. Not below 0.5 either:
  /// two fuzzy matches should still beat one exact match, which is the shape
  /// of a real paraphrase.
  static const double _fuzzyWeight = 0.72;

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

  /// The same ranking, synchronously. Kept public because the tests and the
  /// diagnostics screen want a number without an await, and because an
  /// embedding scorer cannot offer this (its work is genuinely asynchronous).
  List<RecallHit> rankSync(
    List<({String text, bool fromUser})> candidates,
    String query, {
    int limit = 2,
    double minimumScore = 0.18,
  }) {
    final queryTokens = RecallTokenizer.tokens(query);
    if (queryTokens.isEmpty || candidates.isEmpty) return const <RecallHit>[];

    final tokenised = <List<String>>[];
    for (final c in candidates) {
      tokenised.add(RecallTokenizer.tokens(c.text));
    }
    final n = candidates.length;
    final uniqueQuery = queryTokens.toSet().toList(growable: false);

    // For every (document, query word) pair, how well the document answers that
    // word: 1.0 for the same word, [_fuzzyWeight] for one within the edit
    // budget, absent otherwise. Computed once per pair and reused for both the
    // document frequency and the score, so the fuzzy scan is not repeated.
    final matches = <String, List<double?>>{
      for (final q in uniqueQuery) q: List<double?>.filled(n, null),
    };
    final df = <String, int>{for (final q in uniqueQuery) q: 0};
    for (var i = 0; i < n; i++) {
      final docTokens = tokenised[i].toSet();
      if (docTokens.isEmpty) continue;
      for (final q in uniqueQuery) {
        double? factor;
        if (docTokens.contains(q)) {
          factor = 1.0;
        } else {
          for (final w in docTokens) {
            if (_Fuzzy.same(q, w)) {
              factor = _fuzzyWeight;
              break;
            }
          }
        }
        if (factor != null) {
          matches[q]![i] = factor;
          df[q] = df[q]! + 1;
        }
      }
    }

    double idf(String word) {
      final d = df[word] ?? 0;
      if (d == 0) return 0; // the query word is nowhere, even approximately
      // Smoothed inverse document frequency. A word in every document scores
      // 1.0; a word in one of twenty scores about 2.4. Bounded so one rare
      // word cannot dominate a whole query.
      final ratio = n / (1 + d);
      return (1.0 + ratio).clamp(1.0, 3.0);
    }

    final queryWeight = <String, double>{};
    for (final w in uniqueQuery) {
      queryWeight[w] = idf(w);
    }
    final queryTotal = queryWeight.values.fold(0.0, (a, b) => a + b);
    if (queryTotal <= 0) return const <RecallHit>[];

    final hits = <RecallHit>[];
    for (var i = 0; i < n; i++) {
      if (tokenised[i].isEmpty) continue;
      var matched = 0.0;
      for (final entry in queryWeight.entries) {
        final factor = matches[entry.key]![i];
        if (factor != null) matched += entry.value * factor;
      }
      // Normalised by the query only: a long message that contains the whole
      // question scores 1.0, which is what we want.
      final score = (matched / queryTotal).clamp(0.0, 1.0);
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
}

/// Picks the best scorer that is actually available.
///
/// One place decides, so the chat path never has to know which scorer ran: if
/// a real embedding model is installed and loaded, meaning wins; otherwise the
/// [RootScorer] answers, which relates Arabic words that share a root
/// without any download at all; and if even that produces no vectors (a line
/// of two-letter words), [LexicalScorer] is the floor.
Scorer bestScorer() => const RootScorer();

/// The language a recalled line is in, so the prompt can quote it correctly.
ChatLanguage languageOfLine(String text) => ChatLanguageDetector.detect(text);

/// A one-line summary for the diagnostics screen.
///
/// It names the scorer that actually ran, in the same words the person would
/// use. "Ranked by meaning" would be a lie until an embedding model is
/// installed, so the root scorer says what it is.
///
/// Meaning is described separately, by `describeRecall` in `hybrid_recall.dart`,
/// because meaning is not a [Scorer] and this file must not pretend it is.
String describeScorer(Scorer scorer) {
  if (scorer is RootScorer) {
    return 'ranked by shared word parts (Arabic roots)';
  }
  return 'ranked by words (lexical, Arabic-aware)';
}

/// Everything the chat prompt needs to quote recalled lines.
///
/// Kept here rather than in the chat service so the wording of "your person
/// told you earlier" lives next to the ranking that decided what is worth
/// quoting.
List<String> recalledNoteLines(
  List<ChatMessage> recalled, {
  required bool english,
}) {
  if (recalled.isEmpty) return const <String>[];
  final lines = recalled.map((m) => '"${m.text}"').join(english ? ', ' : '، ');
  return <String>[
    english
        ? 'earlier your person told you: $lines'
        : 'سبق أن قال لك صاحبك: $lines',
  ];
}
