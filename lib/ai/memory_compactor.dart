import 'chat_memory.dart';
import 'recall_scorer.dart';

/// What one compaction did, so the caller can log a result instead of
/// claiming one.
class CompactionReport {
  const CompactionReport({
    required this.facts,
    required this.merged,
    required this.droppedStale,
    required this.droppedForRoom,
    required this.before,
  });

  /// The facts to keep, oldest first, in the same order the caller had them.
  final List<MemoryFact> facts;

  /// How many facts were folded into an equivalent one.
  final int merged;

  /// How many long-past `event` facts were dropped.
  final int droppedStale;

  /// How many facts were dropped only because the list was over capacity.
  final int droppedForRoom;

  /// How many facts came in.
  final int before;

  int get after => facts.length;

  /// True when the caller has something to write back.
  bool get changed =>
      merged > 0 || droppedStale > 0 || droppedForRoom > 0 || before != after;

  @override
  String toString() => 'facts $before -> $after '
      '(merged $merged, stale $droppedStale, room $droppedForRoom)';
}

/// Keeps the pet's small fact list from filling up with the same thing said
/// twice and with events that are over.
///
/// ## Why this exists
///
/// [ChatMemory] bounds facts by count: 40. A count bound has no opinion about
/// *which* 40, so the list evicts the oldest fact whenever a new one arrives.
/// That is the wrong trade for two kinds of entry:
///
/// - the same fact said in slightly different words ("likes football",
///   "likes playing football", "أحب كرة القدم", "أحب لعب كرة القدم") burns four
///   slots and tells the model nothing extra;
/// - a past event ("exam tomorrow" from three weeks ago) is dead weight: the
///   follow-up window is four days, so after that it can only push a real
///   memory out.
///
/// So compaction merges equivalent values, drops expired events, and protects
/// the two facts that are not replaceable: the person's name and birthday.
///
/// ## What it does not do
///
/// It does not call a model, does not invent facts, and never rewrites a value
/// it was not given: every value in [CompactionReport.facts] is a value from
/// the input list, byte for byte. That keeps the result explainable and keeps
/// the compactor testable without a phone.
class MemoryCompactor {
  MemoryCompactor._();

  /// Events older than this are no longer a conversation opener. The
  /// follow-up window in `ChatMemory.followUpCandidate` is four days, so this
  /// is generous by design.
  static const Duration staleEventAge = Duration(days: 21);

  /// Facts that are never dropped for room: losing them loses the person.
  static const Set<String> pinnedKinds = <String>{'name', 'birthday'};

  /// The compacted list and what changed.
  static CompactionReport compact(
    List<MemoryFact> facts, {
    required DateTime now,
    int maxFacts = ChatMemory.maxFacts,
  }) {
    final before = facts.length;
    final kept = <MemoryFact>[];
    var merged = 0;
    var droppedStale = 0;

    for (final fact in facts) {
      if (fact.kind == 'event' &&
          now.difference(fact.at) > staleEventAge) {
        droppedStale++;
        continue;
      }
      final valueTokens = RecallTokenizer.tokens(fact.value).toSet();
      final match = _equivalentIndex(kept, fact, valueTokens);
      if (match >= 0) {
        merged++;
        // Same fact, said again: the newest timestamp is the truth, and the
        // longer wording carries more of what the person actually said.
        final existing = kept[match];
        kept[match] = MemoryFact(
          kind: fact.kind,
          value: fact.value.length >= existing.value.length
              ? fact.value
              : existing.value,
          at: fact.at.isAfter(existing.at) ? fact.at : existing.at,
        );
        continue;
      }
      kept.add(fact);
    }

    var droppedForRoom = 0;
    if (kept.length > maxFacts) {
      final pinned = kept.where((f) => pinnedKinds.contains(f.kind)).toList();
      final rest = kept.where((f) => !pinnedKinds.contains(f.kind)).toList();
      final roomForRest = maxFacts - pinned.length;
      if (roomForRest < 0) {
        // Pathological: more pinned facts than the whole budget. Keep the
        // newest pinned ones rather than silently dropping the person's name.
        final keptCount = kept.length;
        pinned.removeRange(0, pinned.length - maxFacts);
        kept
          ..clear()
          ..addAll(pinned);
        droppedForRoom = keptCount - kept.length;
        return CompactionReport(
          facts: kept,
          merged: merged,
          droppedStale: droppedStale,
          droppedForRoom: droppedForRoom,
          before: before,
        );
      }
      final dropped = rest.length - roomForRest;
      if (dropped > 0) {
        rest.removeRange(0, dropped);
        droppedForRoom = dropped;
      }
      kept
        ..clear()
        ..addAll(rest)
        ..addAll(pinned);
    }

    return CompactionReport(
      facts: kept,
      merged: merged,
      droppedStale: droppedStale,
      droppedForRoom: droppedForRoom,
      before: before,
    );
  }

  /// Index in [kept] of a fact of the same kind that says the same thing.
  ///
  /// Equality is on comparable tokens, not on spelling, because the same
  /// subject is written differently by different people and by the same person
  /// on different days. One token set containing the other is treated as the
  /// same subject at different verbosity ("football" / "playing football");
  /// unrelated words are never merged, so two likes stay two likes.
  static int _equivalentIndex(
    List<MemoryFact> kept,
    MemoryFact fact,
    Set<String> valueTokens,
  ) {
    final digits = _digitSignature(fact.value);
    for (var i = 0; i < kept.length; i++) {
      if (kept[i].kind != fact.kind) continue;
      // A number is content. "thing 0" and "thing 1" share every word and
      // mean different things, and the tokenizer drops one-character words,
      // so without this the two would look identical.
      if (_digitSignature(kept[i].value) != digits) continue;
      final existing = RecallTokenizer.tokens(kept[i].value).toSet();
      if (existing.isEmpty || valueTokens.isEmpty) {
        if (kept[i].value.trim().toLowerCase() ==
            fact.value.trim().toLowerCase()) {
          return i;
        }
        continue;
      }
      if (existing.containsAll(valueTokens) ||
          valueTokens.containsAll(existing)) {
        return i;
      }
    }
    return -1;
  }

  /// Every run of digits in [value], so numbers can be compared before words.
  ///
  /// Covers Latin, Arabic-Indic and Persian digits: a phone full of Arabic
  /// writes ٥ as readily as 5.
  static String _digitSignature(String value) => RegExp(r'[0-9٠-٩۰-۹]+')
      .allMatches(value)
      .map((m) => m.group(0))
      .join(',');
}
