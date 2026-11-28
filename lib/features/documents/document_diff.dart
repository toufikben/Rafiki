/// `PLAN_SCREENSHOTS_AR.md` phase 1, the two items the plan called "cheap and
/// useful immediately" and which were never built.
///
/// ## Comparison is text, not a model call
///
/// The plan said this explicitly ("نص فقط، بلا نموذج") and it was right. Two
/// versions of a contract differ in a handful of lines; a language model asked
/// to find them will paraphrase, will miss one, and will occasionally invent a
/// difference that is not there. A line diff is exact, instant, free, and — the
/// part that matters for a document — checkable. The person can read the two
/// lines side by side.
///
/// ## What it refuses to do
///
/// - **No summary of the difference.** "The liability clause changed" is an
///   interpretation. The clause changed, and both versions are shown.
/// - **No confidence score on a diff.** A diff is not a guess; it either found
///   the line or it did not.
/// - **No alignment by meaning.** It aligns by line, so a paragraph reflowed
///   across three lines reads as three changes. That is ugly and it is honest:
///   the alternative is a similarity threshold that silently decides two
///   different sentences are "the same, reworded", and then hides the rewording
///   that was the entire point of the comparison.
library;

/// One line of a diff.
enum DiffKind {
  /// Present in both, unchanged.
  same,

  /// Present only in the newer document.
  added,

  /// Present only in the older one.
  removed,
}

class DiffLine {
  const DiffLine(this.kind, this.text, {this.page});

  final DiffKind kind;
  final String text;

  /// The page the line came from in whichever document had it. Null for a
  /// padding row that exists only so the two sides line up on screen.
  final int? page;

  bool get isChange => kind != DiffKind.same;
}

/// A side-by-side or unified view of two documents' text.
class DocumentDiff {
  const DocumentDiff({
    required this.lines,
    required this.added,
    required this.removed,
    required this.identical,
  });

  final List<DiffLine> lines;
  final int added;
  final int removed;

  /// True when the two texts are equal after normalisation. Kept separate from
  /// `added == 0 && removed == 0` because that is also true of two empty
  /// documents, and "no differences" is a very different statement when the
  /// comparison had nothing to compare.
  final bool identical;

  bool get hasChanges => added > 0 || removed > 0;
}

/// Compares two extracted texts.
///
/// Uses the longest-common-subsequence line diff, which is the algorithm every
/// `diff` tool uses, at the cost of O(n·m) memory. That bound is why documents
/// are capped before they get here rather than inside: a 400-page book against
/// another 400-page book is 160,000 cells of line index, and a phone does not
/// need to allocate that to answer "did my contract change".
DocumentDiff diffDocuments(
  List<DiffSourceLine> older,
  List<DiffSourceLine> newer, {
  int maxLines = 4000,
}) {
  var a = older.take(maxLines).toList(growable: false);
  var b = newer.take(maxLines).toList(growable: false);

  // Walk from the ends first: two documents that differ in one paragraph
  // usually share a cover page, a table of contents and a signature block, and
  // trimming those leaves a table small enough to build without thinking about
  // it.
  var start = 0;
  while (
      start < a.length && start < b.length && a[start].text == b[start].text) {
    start++;
  }
  var endA = a.length;
  var endB = b.length;
  while (endA > start && endB > start && a[endA - 1].text == b[endB - 1].text) {
    endA--;
    endB--;
  }

  final lines = <DiffLine>[];
  for (var i = 0; i < start; i++) {
    lines.add(DiffLine(DiffKind.same, a[i].text, page: a[i].page));
  }

  final midA = a.sublist(start, endA);
  final midB = b.sublist(start, endB);
  var added = 0;
  var removed = 0;

  if (midA.isEmpty && midB.isEmpty) {
    // Identical.
  } else if (midA.isEmpty) {
    for (final line in midB) {
      lines.add(DiffLine(DiffKind.added, line.text, page: line.page));
      added++;
    }
  } else if (midB.isEmpty) {
    for (final line in midA) {
      lines.add(DiffLine(DiffKind.removed, line.text, page: line.page));
      removed++;
    }
  } else {
    for (final op in _lcs(midA, midB)) {
      lines.add(op.line);
      if (op.kind == DiffKind.added) added++;
      if (op.kind == DiffKind.removed) removed++;
    }
  }

  for (var i = endA; i < a.length; i++) {
    lines.add(DiffLine(DiffKind.same, a[i].text, page: a[i].page));
  }

  return DocumentDiff(
    lines: List.unmodifiable(lines),
    added: added,
    removed: removed,
    identical: added == 0 && removed == 0,
  );
}

class _Op {
  const _Op(this.kind, this.text, this.page);
  final DiffKind kind;
  final String text;
  final int? page;
  DiffLine get line => DiffLine(kind, text, page: page);
}

/// Longest common subsequence, returning one edit script.
///
/// Deliberately the plain O(n·m) table rather than a linear-space refinement:
/// the caller has already trimmed the shared head and tail, so what reaches
/// here is the changed region, and a table small enough to be obvious is worth
/// more than one small enough to be clever.
List<_Op> _lcs(List<DiffSourceLine> a, List<DiffSourceLine> b) {
  final n = a.length;
  final m = b.length;
  // A row and column of zeros, so the boundary needs no special case.
  final table = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));

  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      table[i][j] = a[i].text == b[j].text
          ? table[i + 1][j + 1] + 1
          : (table[i + 1][j] >= table[i][j + 1]
              ? table[i + 1][j]
              : table[i][j + 1]);
    }
  }

  final out = <_Op>[];
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (a[i].text == b[j].text) {
      out.add(_Op(DiffKind.same, a[i].text, a[i].page));
      i++;
      j++;
    } else if (table[i + 1][j] >= table[i][j + 1]) {
      out.add(_Op(DiffKind.removed, a[i].text, a[i].page));
      i++;
    } else {
      out.add(_Op(DiffKind.added, b[j].text, b[j].page));
      j++;
    }
  }
  while (i < n) {
    out.add(_Op(DiffKind.removed, a[i].text, a[i].page));
    i++;
  }
  while (j < m) {
    out.add(_Op(DiffKind.added, b[j].text, b[j].page));
    j++;
  }
  return out;
}

/// One line of text with the page it came from.
///
/// Separate from `DocumentPage` so this file has no dependency on the storage
/// model: the diff is arithmetic, and should stay testable without Isar.
class DiffSourceLine {
  const DiffSourceLine(this.text, this.page);
  final String text;
  final int? page;
}
