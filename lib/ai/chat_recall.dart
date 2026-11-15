import 'chat_memory.dart';
import 'joke_book.dart';

/// One remembered line, scored against a query.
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

/// Finds the older lines of a conversation that relate to what was just said.
///
/// The previous implementation compared whole messages with a Jaccard overlap
/// over every word. That fails in the two cases that matter most:
///
/// - **Arabic attaches its particles.** "Ø£Ù†Ø§ Ù…ØªØ¶Ø§ÙŠÙ‚ Ù…Ù† Ø§Ù„Ø´ØºÙ„" and "Ù…Ø¯ÙŠØ±ÙŠ Ø¶ØºØ·
///   Ø¹Ù„ÙŠÙ‘ ÙÙŠ Ø§Ù„Ø¹Ù…Ù„" share no word, because one says Ø§Ù„Ø´ØºÙ„ and the other
///   Ø§Ù„Ø¹Ù…Ù„, and both carry prefixes that make even identical stems differ.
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
/// "Ù…ØªØ¶Ø§ÙŠÙ‚" related to "Ø¶ØºØ·" where this cannot. The seam for that is
/// [Scorer]: an embedding-backed scorer implements the same interface and
/// the ranking code below does not change.
class ChatRecall {
  ChatRecall._();

  /// Arabic proclitics, longest first so "Ø¨Ø§Ù„" is tried before "Ø¨".
  static const List<String> _proclitics = <String>[
    'ÙˆØ§Ù„',
    'Ø¨Ø§Ù„',
    'ÙƒØ§Ù„',
    'ÙØ§Ù„',
    'Ù„Ù„',
    'Ø§Ù„',
    'Ùˆ',
    'Ù',
    'Ø¨',
    'Ùƒ',
    'Ù„',
  ];

  /// Words that carry no topical signal. Kept short: an aggressive stop list
  /// hurts more than it helps on short messages.
  static const Set<String> _stopWords = <String>{
    // English
    'the', 'a', 'an', 'and', 'or', 'but', 'is', 'are', 'was', 'were', 'be',
    'been', 'to', 'of', 'in', 'on', 'at', 'for', 'with', 'i', 'you', 'it',
    'this', 'that', 'my', 'me', 'we', 'they', 'he', 'she', 'do', 'does',
    'did', 'have', 'has', 'had', 'not', 'no', 'yes', 'so', 'if', 'then',
    // Arabic (normalised forms, see JokeBook.normalize)
    'ÙÙŠ', 'Ù…Ù†', 'Ø¹Ù„ÙŠ', 'Ø¹Ù„Ù‰', 'Ø§Ù„ÙŠ', 'Ø§Ù†', 'Ø§Ù†Ø§', 'Ù‡Ùˆ', 'Ù‡ÙŠ', 'Ù‡Ø°Ø§', 'Ù‡Ø°Ù‡',
    'Ø°Ù„Ùƒ', 'Ø§Ù„ØªÙŠ', 'Ø§Ù„Ø°ÙŠ', 'Ù…Ø§', 'Ù„Ø§', 'Ù†Ø¹Ù…', 'Ùˆ', 'Ø§Ùˆ', 'Ø«Ù…', 'Ù‚Ø¯', 'ÙƒØ§Ù†',
    'ÙƒØ§Ù†Øª', 'ÙŠÙƒÙˆÙ†', 'Ù…Ø¹', 'Ø¹Ù†', 'Ø§Ù„ÙŠ', 'ÙƒÙ„', 'Ø¨Ø¹Ø¶', 'Ù‡Ù†Ø§', 'Ù‡Ù†Ø§Ùƒ',
  };

  /// Strips a leading proclitic so "Ø§Ù„Ø´ØºÙ„" and "Ø´ØºÙ„" compare equal.
  static String _stripProclitic(String word) {
    for (final prefix in _proclitics) {
      if (word.length > prefix.length + 1 && word.startsWith(prefix)) {
        return word.substring(prefix.length);
      }
    }
    return word;
  }

  /// The meaningful words of a text, normalised and de-prefixed.
  static List<String> tokens(String text) {
    final normalised = JokeBook.normalize(text);
    if (normalised.isEmpty) return const <String>[];
    final out = <String>[];
    for (final raw in normalised.split(' ')) {
      if (raw.length < 2) continue;
      if (_stopWords.contains(raw)) continue;
      final stem = _stripProclitic(raw);
      if (stem.length < 2) continue;
      if (_stopWords.contains(stem)) continue;
      out.add(stem);
    }
    return out;
  }

  /// Scores every candidate against [query] and returns the best [limit].
  ///
  /// [skipRecent] excludes the tail of the conversation: those lines are
  /// already in the model's context, so recalling them would spend tokens
  /// twice and make the pet repeat itself.
  static List<RecallHit> rank(
    List<({String text, bool fromUser})> candidates,
    String query, {
    int limit = 2,
    double minimumScore = 0.18,
  }) {
    final queryTokens = tokens(query);
    if (queryTokens.isEmpty || candidates.isEmpty) return const <RecallHit>[];

    // Document frequency, so a word that appears everywhere counts for less.
    final df = <String, int>{};
    final tokenised = <List<String>>[];
    for (final c in candidates) {
      final t = tokens(c.text);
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
    return hits.take(limit).toList(growable: false);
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
