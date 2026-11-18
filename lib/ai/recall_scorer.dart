import 'chat_language.dart';
import 'chat_memory.dart';
import 'joke_book.dart';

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

  /// One token, without its proclitic and without the definite article.
  static String _stripProclitic(String word) {
    for (final prefix in _proclitics) {
      if (word.length > prefix.length + 1 && word.startsWith(prefix)) {
        return word.substring(prefix.length);
      }
    }
    return word;
  }

  /// The comparable words of a message: lower-cased, punctuation removed,
  /// proclitics stripped, stop words dropped, duplicates collapsed.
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
/// words. But swapping the scorer must not mean rewriting recall, the chat
/// service, or the prompt. So the ranking is behind this interface, and
/// [LexicalScorer] is the default implementation.
///
/// A future `EmbeddingScorer` implements the same three members. Nothing else
/// in the app changes.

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

/// The shipped scorer: stripped tokens, bounded inverse document frequency,
/// normalised by the query.
///
/// Arabic attaches its particles — "العمل" becomes "بالعمل" — so each token is
/// stripped of its proclitics before comparison. A short precise question is
/// normalised by its own length, not by the union with the candidate, so a
/// three-word question can score high against a twenty-word message that
/// contains it.
class LexicalScorer implements Scorer {
  const LexicalScorer();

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

    // Document frequency, so a word that appears everywhere counts for less.
    final df = <String, int>{};
    final tokenised = <List<String>>[];
    for (final c in candidates) {
      final t = RecallTokenizer.tokens(c.text);
      tokenised.add(t);
      for (final w in t.toSet()) {
        df[w] = (df[w] ?? 0) + 1;
      }
    }
    final n = candidates.length;

    double idf(String word) {
      final d = df[word] ?? 0;
      if (d == 0) return 0; // the query word is not in the corpus at all
      // Smoothed inverse document frequency. A word in every document scores
      // 1.0; a word in one of twenty scores about 2.4. Bounded so one rare
      // word cannot dominate a whole query.
      final ratio = n / (1 + d);
      return (1.0 + ratio).clamp(1.0, 3.0);
    }

    final queryWeight = <String, double>{};
    for (final w in queryTokens.toSet()) {
      queryWeight[w] = idf(w);
    }
    final queryTotal = queryWeight.values.fold(0.0, (a, b) => a + b);
    if (queryTotal <= 0) return const <RecallHit>[];

    final hits = <RecallHit>[];
    for (var i = 0; i < candidates.length; i++) {
      final docTokens = tokenised[i].toSet();
      if (docTokens.isEmpty) continue;
      var matched = 0.0;
      for (final entry in queryWeight.entries) {
        if (docTokens.contains(entry.key)) matched += entry.value;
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

/// Ranks by meaning rather than by word, once an embedding model is installed.
///
/// This is the seam the product needs and the code could not previously
/// express: two ways of saying the same thing share no token, so the lexical
/// scorer finds nothing and the pet appears to have forgotten. A shared vector
/// space finds them.
///
/// It is not implemented yet, and it says so rather than pretending: [isReady]
/// is false, so the caller keeps using [LexicalScorer] and the pet keeps
/// working. When the embedding model ships, this becomes the only file that
/// changes.
class EmbeddingScorer implements Scorer {
  const EmbeddingScorer();

  @override
  bool get isReady => false;

  @override
  Future<List<RecallHit>> rank(
    List<({String text, bool fromUser})> candidates,
    String query, {
    int limit = 2,
    double minimumScore = 0.18,
  }) async {
    // Deliberately the lexical answer, not an exception. A caller that forgets
    // to check [isReady] gets today's behaviour instead of a crash in the chat
    // path, which is the worst possible place to fail.
    return const LexicalScorer().rank(
      candidates,
      query,
      limit: limit,
      minimumScore: minimumScore,
    );
  }
}

/// Picks the best scorer that is actually available.
///
/// One place decides, so the chat path never has to know which scorer ran:
/// if the embedding model is installed and loaded, meaning wins; otherwise the
/// lexical scorer answers and the app is unchanged.
Scorer bestScorer({Scorer? embeddings}) {
  if (embeddings != null && embeddings.isReady) return embeddings;
  return const LexicalScorer();
}

/// The language a recalled line is in, so the prompt can quote it correctly.
ChatLanguage languageOfLine(String text) => ChatLanguageDetector.detect(text);

/// A one-line summary for the diagnostics screen.
String describeScorer(Scorer scorer) => scorer is EmbeddingScorer
    ? 'ranked by meaning (embeddings)'
    : 'ranked by words (lexical, Arabic-aware)';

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
