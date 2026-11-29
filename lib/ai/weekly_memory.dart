import 'chat_memory.dart';

/// Seven days of remembered facts, as one short paragraph.
///
/// ## Why this and not a model-written paragraph
///
/// `ROADMAP.md` 6 asks the model to compress a week of conversation into a
/// paragraph. That means sending the child's conversation to the model every
/// week, and a model rewriting a fact can quietly change it: "exam on Tuesday"
/// becomes "a big test soon", then "something scary at school". A pet who
/// remembers the wrong thing is worse than a pet who remembers less.
///
/// So the compression here is arithmetic over [MemoryFact] records already
/// stored on the phone: group by kind, count, keep the newest example. No
/// network, no inference, no invented detail. The caller puts the result in
/// the pet's system instruction, where it becomes the long-term character the
/// roadmap asks for without asking a model to author the child's history.
class WeeklyMemory {
  const WeeklyMemory({
    required this.from,
    required this.to,
    required this.lines,
    required this.totalFacts,
  });

  /// The window covered, inclusive.
  final DateTime from;
  final DateTime to;

  /// One line per fact kind in the week, oldest kind first, each a literal
  /// fact from the store.
  final List<String> lines;

  /// How many facts fell inside the window, including ones folded into a line.
  final int totalFacts;

  bool get isEmpty => totalFacts == 0;

  /// A single paragraph for the prompt, or '' for an empty week.
  String toPromptText({bool english = true}) {
    if (isEmpty) return '';
    return english
        ? 'This week you learned: ${lines.join('; ')}.'
        : 'هذا الأسبوع تعلمت: ${lines.join('; ')}.';
  }

  @override
  String toString() => 'WeeklyMemory($totalFacts facts, ${lines.length} kinds)';
}

/// Builds the memory paragraph for the seven days ending at [now].
///
/// Parameters instead of `DateTime.now()` so a test can pin the window.
/// A summary whose week moves with the clock is a summary nobody can check.
WeeklyMemory buildWeeklyMemory(
  List<MemoryFact> facts, {
  required DateTime now,
  int days = 7,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final from = today.subtract(Duration(days: days - 1));
  // End of today, not `now`: a fact written ten minutes after the screen was
  // opened is still part of the same calendar day.
  final to = today.add(const Duration(days: 1));

  final inWindow = facts
      .where((f) => !f.at.isBefore(from) && f.at.isBefore(to))
      .toList()
    ..sort((a, b) => a.at.compareTo(b.at));

  if (inWindow.isEmpty) {
    return WeeklyMemory(
        from: from, to: to, lines: const <String>[], totalFacts: 0);
  }

  // Group by kind, keep the order the kinds first appeared in. Within a kind
  // keep distinct values, newest last, so "football" then "chess" is reported
  // as both and not folded into whichever one happened to arrive first.
  final byKind = <String, List<String>>{};
  for (final fact in inWindow) {
    final values = byKind.putIfAbsent(fact.kind, () => <String>[]);
    if (!values.contains(fact.value)) values.add(fact.value);
  }

  final lines = <String>[
    for (final entry in byKind.entries)
      '${entry.key}: ${entry.value.join(', ')}',
  ];
  return WeeklyMemory(
    from: from,
    to: to,
    lines: lines,
    totalFacts: inWindow.length,
  );
}
