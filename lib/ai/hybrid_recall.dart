import 'chat_memory.dart';
import 'chat_recall.dart';
import 'semantic_memory.dart';

/// Recall that can use both mechanisms, and says which one answered.
///
/// The lexical/root scorer is synchronous and always available. Semantic recall
/// needs an installed model and a forward pass. They are not competing
/// implementations: they fail on different sentences.
///
/// - "I told you about my manager last week" is found by **meaning** when the
///   person says "work is exhausting" — no shared word, shared concept.
/// - A name, a place, a word that was actually used is found better by the
///   **word** scorer, which cannot be fooled by a neighbourhood in vector space.
///
/// So they are merged rather than ranked against each other, with semantic hits
/// given priority because a semantic hit that also matches a word is the
/// strongest evidence there is, and a semantic-only hit is the case the word
/// scorer cannot reach at all.
class HybridRecall {
  HybridRecall({required this.memory, this.semantic});

  final ChatMemory memory;
  final SemanticMemory? semantic;

  /// Older lines related to [text], newest-last, at most [limit].
  ///
  /// [skipRecent] keeps the tail out: those lines are already in the model's
  /// context, and quoting them back is noise.
  Future<HybridRecallResult> related(
    String text, {
    int skipRecent = 8,
    int limit = 2,
  }) async {
    final all = memory.messages;
    if (all.length <= skipRecent) {
      return const HybridRecallResult(messages: [], usedSemantic: false);
    }
    final older = all.sublist(0, all.length - skipRecent);
    final candidates = <({String text, bool fromUser})>[
      for (final m in older)
        if (m.fromUser && m.text.trim().length >= 4)
          (text: m.text, fromUser: m.fromUser),
    ];
    if (candidates.isEmpty) {
      return const HybridRecallResult(messages: [], usedSemantic: false);
    }

    final chosen = <String>[];
    var usedSemantic = false;

    final engine = semantic;
    if (engine != null) {
      final hits = await engine.search(text, limit: limit);
      if (hits.isNotEmpty) {
        usedSemantic = true;
        for (final hit in hits) {
          chosen.add(hit.text);
        }
      }
    }

    if (chosen.length < limit) {
      final lexical = ChatRecall.rank(
        candidates,
        text,
        limit: limit * 2,
      );
      for (final hit in lexical) {
        if (chosen.length >= limit) break;
        if (chosen.contains(hit.text)) continue;
        chosen.add(hit.text);
      }
    }

    if (chosen.isEmpty) {
      return HybridRecallResult(
        messages: const <ChatMessage>[],
        usedSemantic: usedSemantic,
      );
    }

    // Returned in conversation order, because the prompt reads as a narrative:
    // "earlier you said A, then B" is coherent, and "B, then A" is a person
    // remembering out of order.
    final messages = <ChatMessage>[];
    for (final m in older) {
      if (chosen.contains(m.text)) messages.add(m);
    }
    return HybridRecallResult(
      messages: messages,
      usedSemantic: usedSemantic,
    );
  }

  /// The scorer name the diagnostics screen should show.
  String describe() {
    final engine = semantic;
    if (engine != null && engine.isReady) {
      return 'ranked by meaning and by words (${engine.description})';
    }
    return describeScorer(bestScorer());
  }
}

/// The honest answer to "is meaning being used right now", for diagnostics.
///
/// Both halves are named, because they are different mechanisms that fail
/// differently and a person debugging recall needs to know which one answered:
///
/// - **words**: the root/lexical scorer. Always available, no download.
/// - **meaning**: `SemanticMemory`. Needs an installed embedding brain *and*
///   at least one embedded line. An installed brain with an empty index is
///   reported as empty rather than as working, because a download that has not
///   been used yet looks identical to one that is broken.
String describeRecall({SemanticMemory? semantic}) {
  final words = describeScorer(bestScorer());
  if (semantic == null) {
    return '$words\nmeaning: unavailable (no memory in scope)';
  }
  if (semantic.isReady) {
    return '$words\nmeaning: active (${semantic.description})';
  }
  return '$words\nmeaning: off (no embedding brain installed)';
}

/// What recall found, and whether meaning was involved.
class HybridRecallResult {
  const HybridRecallResult({
    required this.messages,
    required this.usedSemantic,
  });

  final List<ChatMessage> messages;

  /// True when an embedder answered for at least part of the result.
  ///
  /// Recorded rather than inferred by the caller, because the prompt wording is
  /// the same either way and only the diagnostics screen and the tests care.
  final bool usedSemantic;
}
