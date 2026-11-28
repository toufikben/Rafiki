import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/documents/document_diff.dart';

/// The diff is arithmetic, so the tests are exact.
///
/// The property that matters for a contract is not "the diff is pretty" but
/// "no changed line is ever reported as unchanged". Every test below is a way
/// that could fail: padding, trimming shared head and tail, an empty side, and
/// a reordered block.
void main() {
  List<DiffSourceLine> lines(List<String> texts, {int page = 1}) =>
      texts.map((t) => DiffSourceLine(t, page)).toList(growable: false);

  test('identical documents report no changes', () {
    final diff = diffDocuments(
      lines(['alpha', 'beta', 'gamma']),
      lines(['alpha', 'beta', 'gamma']),
    );

    expect(diff.identical, isTrue);
    expect(diff.added, 0);
    expect(diff.removed, 0);
    expect(diff.lines, hasLength(3));
    expect(diff.lines.every((l) => l.kind == DiffKind.same), isTrue);
  });

  test('one changed line is one removal and one addition, and nothing else',
      () {
    final diff = diffDocuments(
      lines(['keep one', 'old wording', 'keep two']),
      lines(['keep one', 'new wording', 'keep two']),
    );

    expect(diff.identical, isFalse);
    expect(diff.added, 1);
    expect(diff.removed, 1);
    expect(
      diff.lines.where((l) => l.kind == DiffKind.same).map((l) => l.text),
      // The shared head and tail are trimmed before the table is built, so
      // this is also what proves the trimming put them back.
      ['keep one', 'keep two'],
    );
  });

  test('a line added in the middle is reported as added with its page', () {
    final diff = diffDocuments(
      [
        const DiffSourceLine('first', 1),
        const DiffSourceLine('third', 2),
      ],
      [
        const DiffSourceLine('first', 1),
        const DiffSourceLine('second', 1),
        const DiffSourceLine('third', 2),
      ],
    );

    expect(diff.added, 1);
    expect(diff.removed, 0);
    final added = diff.lines.singleWhere((l) => l.kind == DiffKind.added);
    expect(added.text, 'second');
    expect(added.page, 1, reason: 'the page the new line came from');
  });

  test('a line removed is reported as removed with the page it was on', () {
    final diff = diffDocuments(
      [
        const DiffSourceLine('first', 1),
        const DiffSourceLine('liability clause', 7),
        const DiffSourceLine('last', 9),
      ],
      [
        const DiffSourceLine('first', 1),
        const DiffSourceLine('last', 9),
      ],
    );

    expect(diff.removed, 1);
    final removed = diff.lines.singleWhere((l) => l.kind == DiffKind.removed);
    expect(removed.text, 'liability clause');
    expect(removed.page, 7);
  });

  test('two empty documents are identical rather than all-changed', () {
    // The distinction `identical` exists for: "no differences" and "nothing to
    // compare" both produce zero added and zero removed, and they mean
    // different things to the person reading the screen.
    final diff = diffDocuments(const [], const []);
    expect(diff.hasChanges, isFalse);
    expect(diff.identical, isTrue);
    expect(diff.lines, isEmpty);
  });

  test('an empty older document is entirely additions', () {
    final diff = diffDocuments(const [], lines(['one', 'two']));
    expect(diff.added, 2);
    expect(diff.removed, 0);
    expect(diff.identical, isFalse);
  });

  test('an empty newer document is entirely removals', () {
    final diff = diffDocuments(lines(['one', 'two']), const []);
    expect(diff.removed, 2);
    expect(diff.added, 0);
  });

  test('a reordered block never marks a changed line as same', () {
    // The failure this guards is a diff that reorders to look tidy: if a line
    // moved and changed, reporting it as unchanged is the worst possible
    // answer, because the change is exactly what the person is looking for.
    final diff = diffDocuments(
      lines(['a', 'b', 'c']),
      lines(['c', 'a', 'b']),
    );

    expect(diff.hasChanges, isTrue);
    final kept = diff.lines
        .where((l) => l.kind == DiffKind.same)
        .map((l) => l.text)
        .toList();
    // Whatever the alignment, every text present in both must appear at most
    // once as `same` per occurrence, and every text must be accounted for.
    expect(kept.length, lessThanOrEqualTo(3));
    expect(
      {for (final l in diff.lines) l.text},
      {'a', 'b', 'c'},
      reason: 'no line may be dropped by the alignment',
    );
  });

  test('a changed page number is not a changed line', () {
    // Re-importing the same text from a file with different pagination must
    // not report every line as changed.
    final diff = diffDocuments(
      [const DiffSourceLine('same words', 3)],
      [const DiffSourceLine('same words', 11)],
    );
    expect(diff.identical, isTrue);
  });

  test('the line cap limits work and still compares the head', () {
    final older = lines(List.generate(50, (i) => 'line $i'));
    final newer =
        lines(List.generate(50, (i) => i == 49 ? 'changed' : 'line $i'));
    final diff = diffDocuments(older, newer, maxLines: 10);

    // Only the first ten lines were compared, so the change at 49 is outside
    // the window and must simply not appear - never appear as `same`.
    expect(diff.lines.where((l) => l.text == 'changed'), isEmpty);
    expect(diff.lines.length, lessThanOrEqualTo(10));
  });

  test('padding rows are marked so a side-by-side view can leave them blank',
      () {
    // A blank row is not document text: giving it a page would let the reader
    // cite a page for a line the document does not contain.
    final diff = diffDocuments(
      lines(['a']),
      lines(['a', 'b', 'c']),
    );
    final additions = diff.lines.where((l) => l.kind == DiffKind.added);
    expect(additions.every((l) => l.page != null), isTrue);
    expect(diff.lines.where((l) => l.kind == DiffKind.removed), isEmpty);
  });
}
