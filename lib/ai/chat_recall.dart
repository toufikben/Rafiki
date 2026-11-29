import 'chat_memory.dart';
import 'recall_scorer.dart';
import 'root_scorer.dart';
export 'recall_scorer.dart'
    show
        RecallHit,
        Scorer,
        LexicalScorer,
        EmbeddingScorer,
        bestScorer,
        describeScorer;
export 'root_scorer.dart' show RootScorer, ArabicRoot;

/// Finds the older lines of a conversation that relate to what was just said.
///
/// The previous implementation compared whole messages with a Jaccard overlap
/// over every word. That fails in the two cases that matter most:
///
/// - **Arabic attaches its particles.** "أنا متضايق من الشغل" and "مديري ضغط
///   عليّ في العمل" share no word, because one says الشغل and the other
///   العمل, and both carry prefixes that make even identical stems differ.
/// - **Short messages drown.** A three-word question compared against a
///   twenty-word message scores near zero even when it is exactly on topic,
///   because the denominator is the union of both vocabularies.
///
/// This scorer fixes both: it strips the Arabic proclitics and the definite
/// article before comparing, weights rare words above common ones, and
/// normalises by the query length rather than the union, so a short precise
/// question can score high against a long message.
///
/// It is still lexical, not semantic. A real embedding model would find
/// "متضايق" related to "ضغط" where this cannot. The seam for that is
/// [Scorer]: an embedding-backed scorer implements the same interface and
/// the ranking code below does not change.
class ChatRecall {
  ChatRecall._();

  /// Tokenisation lives in the scorer, so there is one definition of what a
  /// comparable word is. Exposed here because callers already use it.
  static List<String> tokens(String text) => RecallTokenizer.tokens(text);

  /// The ranking, delegated so there is exactly one implementation.
  ///
  /// This class keeps its static surface because callers and tests already use
  /// it, but the arithmetic lives in a [Scorer] now: two copies of a scoring
  /// rule drift, and the one nobody reads wins.
  ///
  /// The best available scorer is asked first. It is the [SubwordScorer] until
  /// an embedding model is installed, which is why a paraphrase that shares
  /// only the root of a word is found rather than missed. The ranking stays
  /// synchronous because the chat path ranks before it generates anything and
  /// an embedding scorer, when there is one, will have to offer a synchronous
  /// path or run behind this one.
  static List<RecallHit> rank(
    List<({String text, bool fromUser})> candidates,
    String query, {
    int limit = 2,
    double minimumScore = 0.18,
  }) {
    final scorer = bestScorer();
    if (scorer is RootScorer) {
      return scorer.rankSync(
        candidates,
        query,
        limit: limit,
        minimumScore: minimumScore,
      );
    }
    return const LexicalScorer().rankSync(
      candidates,
      query,
      limit: limit,
      minimumScore: minimumScore,
    );
  }

  /// The single best line, or null when nothing is relevant enough.
  static RecallHit? best(
    List<({String text, bool fromUser})> candidates,
    String query,
  ) {
    final hits = rank(candidates, query, limit: 1);
    return hits.isEmpty ? null : hits.first;
  }

  /// Older lines of a conversation related to [text], newest-last.
  ///
  /// The shape the chat service already calls: it hands over the memory and
  /// the message, and gets back whole messages to quote. [skipRecent] keeps
  /// the tail out, because those lines are already in the model's context.
  static List<ChatMessage> related(
    ChatMemory memory,
    String text, {
    int skipRecent = 8,
    int limit = 2,
  }) {
    final all = memory.messages;
    if (all.length <= skipRecent) return const <ChatMessage>[];
    final older = all.sublist(0, all.length - skipRecent);
    // Only the person's own lines are worth recalling: quoting the pet back
    // to itself adds nothing and reads as a loop.
    final candidates = <({String text, bool fromUser})>[
      for (final m in older)
        if (m.fromUser && m.text.trim().length >= 4)
          (text: m.text, fromUser: m.fromUser),
    ];
    if (candidates.isEmpty) return const <ChatMessage>[];
    final hits = rank(candidates, text, limit: limit);
    if (hits.isEmpty) return const <ChatMessage>[];
    // Restore chronological order: the model reads a conversation forwards,
    // and a reversed pair of quotes reads as nonsense.
    hits.sort((a, b) => a.index.compareTo(b.index));
    return [for (final h in hits) older[h.index]];
  }
}
